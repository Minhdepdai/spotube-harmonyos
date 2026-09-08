/**
 * Query-string helpers.
 *
 * The ArkTS runtime does not guarantee the Web globals `URL` and
 * `URLSearchParams` — those live in `@ohos.url` with a different shape. Rather
 * than depend on that surface, encoding/decoding is done here on top of
 * `encodeURIComponent`, which is standard ECMAScript and always present.
 *
 * This matters most for the custom-scheme OAuth callback (`spotube://auth?…`),
 * which strict URL parsers can reject outright.
 */

export function buildQuery(params: Record<string, string>): string {
  const parts: string[] = [];
  for (const key of Object.keys(params)) {
    parts.push(`${encodeURIComponent(key)}=${encodeURIComponent(params[key])}`);
  }
  return parts.join('&');
}

/** Parses `?a=b&c=d`, tolerating a fragment and form-style `+` for spaces. */
export function parseQuery(rawUrl: string): Record<string, string> {
  const out: Record<string, string> = {};

  const qIndex = rawUrl.indexOf('?');
  if (qIndex < 0) return out;

  let query = rawUrl.slice(qIndex + 1);
  const hashIndex = query.indexOf('#');
  if (hashIndex >= 0) query = query.slice(0, hashIndex);
  if (!query) return out;

  for (const pair of query.split('&')) {
    if (!pair) continue;

    const eq = pair.indexOf('=');
    const rawKey = eq >= 0 ? pair.slice(0, eq) : pair;
    const rawValue = eq >= 0 ? pair.slice(eq + 1) : '';

    out[safeDecode(rawKey)] = safeDecode(rawValue);
  }
  return out;
}

function safeDecode(value: string): string {
  const normalised = value.replace(/\+/g, ' ');
  try {
    return decodeURIComponent(normalised);
  } catch (_) {
    // A truncated or malformed escape sequence — keep the raw text rather than
    // throwing, so the caller can report a useful auth error.
    return normalised;
  }
}
