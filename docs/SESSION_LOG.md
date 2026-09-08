# Session Log

A running record of how this port was designed and built, including the decisions
that are not recoverable from the code alone and the bugs found along the way.

---

## 1. Origin

The starting question was whether SpotTube is open source. It is — BSD-4-Clause,
by Kingkor Roy Tirtho. From there the goal became a HarmonyOS API 24 port.

Two constraints shaped everything:

- **No DevEco Studio on the machine.** Nothing in this repo has been compiled.
  It was authored from the HarmonyOS API surface and the upstream Flutter source,
  and verified only by static inspection.
- **A full port, not a wrapper.** No Flutter engine, no bridge module, no
  embedded Dart. Native ArkTS throughout.

## 2. The blocking problem: Hetu Script VM

SpotTube v5 does not contain its Spotify logic as Dart. It moved to a
"Bring Your Own Music Metadata" plugin architecture where metadata sources are
Hetu Script programs shipped as **compiled bytecode** (`spotube_plugin.out`).

That matters twice over:

1. Hetu is a Dart-implemented scripting VM. Porting a VM to ArkTS to then run
   someone else's bytecode is a large, thankless project.
2. The Spotify logic itself is not available as source — only as bytecode.

**Decision (Option A):** drop the plugin layer entirely. Implement the Spotify
Web API, the OAuth PKCE flow, and the YouTube resolution directly in ArkTS.

The cost is that this port cannot load third-party metadata plugins. The benefit
is that the whole audio path is readable, debuggable, and has no VM in it.

## 3. YouTube without a Google SDK

HarmonyOS has no Google Play Services and there is no YouTube SDK to lean on.
SpotTube upstream ships three backends (`youtube_explode_dart`, a NewPipe
extractor, and `yt-dlp`) — none of which are portable here.

**Decision:** talk to the **Innertube API** directly over HTTP.

The useful detail is the client context. Using `clientName: "ANDROID"` makes
YouTube return stream URLs that are directly playable — the `signatureCipher`
field that requires JavaScript-based signature solving is absent for this
client. That removes an entire reverse-engineering subproject.

Audio format preference, in order:

| itag | container | notes |
|---|---|---|
| 251 | webm/opus | ~160 kbps, best quality |
| 140 | m4a/aac | ~128 kbps, widest decoder support |
| 250 | webm/opus | ~70 kbps |
| 249 | webm/opus | ~50 kbps |

Falls back to the highest-bitrate audio format with a URL if none match.

Track matching appends `audio` to the query, prefers channels ending in
`- Topic` (YouTube's auto-generated music channel — usually the exact master
recording), and requires the video duration to be within 10 seconds of the
Spotify track duration.

## 4. Bugs found and fixed while building

These are recorded because each one would have been a silent runtime failure
that only shows up on a device.

### `pkce.ets` — three separate failures

- `new util.TextEncoder()` was called without importing `util`. Guaranteed
  `ReferenceError` on the first login attempt.
- `btoa()` does not exist in the ArkTS runtime. Replaced with
  `util.Base64Helper().encodeToStringSync()`.
- The code verifier was generated with `Math.random()`. This is not a
  cosmetic issue: PKCE's entire security property rests on the verifier being
  unpredictable. Replaced with `cryptoFramework.createRandom().generateRandomSync()`.

### `URL` / `URLSearchParams` are not ArkTS globals

`SpotifyAuthService` used both. ArkTS exposes these through `@ohos.url` under
different names (`URLParams`) with a different shape. Rather than depend on that
surface, query building and parsing now go through `utils/query.ets`, which is
built on `encodeURIComponent` — standard ECMAScript, always present.

This also fixes a latent problem: strict URL parsers frequently reject custom
schemes, and the OAuth callback is `spotube://auth?code=…`.

### Tokens lived only in RAM

`KeystoreService.saveTokens()` wrote to a plain in-memory object despite a
comment claiming HUKS-backed storage. Every app restart would have logged the
user out. Now backed by `@ohos.data.preferences` with an in-memory mirror so the
UI's synchronous `isAuthenticated()` checks still work.

The comment was also corrected — the values are **not** HUKS-encrypted yet.
App sandboxing makes this hardening rather than an open hole, but it is listed
as a TODO and should not be described as done.

### Unbounded retry loops

- `SpotifyApiService.get()` recursed on 401 after a token refresh. If the new
  token was also rejected, it recursed until the stack died. Now retries once.
- `refreshAccessToken()` had no serialisation, so concurrent 401s could fire
  several refreshes and burn a rotating refresh token. Now deduped through a
  shared in-flight promise.

### PKCE state did not survive a cold start

The verifier was held in an instance field. If the OS delivered the
`spotube://auth` deep link to a freshly launched process, the verifier was gone
and the authorization code was unusable. Pending verifier and state are now
persisted, and `EntryAbility` parks the callback URL for `SplashPage` to drain.

### `onLoadIntercept` must be synchronous

The WebView callback returns a boolean deciding whether to block navigation.
The first version was `async` and returned a promise, so the redirect was never
actually intercepted. The token exchange is now fired detached and the UI flips
to a busy overlay.

### Playlist tracks were fetched without the playlist

`LibraryView.playPlaylist()` called `getPlaylistTracks(PAGE_SIZE, 0)`, missing
the id argument entirely.

### Nested vertical scrolling

Album and artist grids were `Grid` components inside a vertical `Scroll`. A Grid
is its own scroll container and the two fight over the gesture. Replaced with
chunked `Row` layouts.

## 5. Current structure

```
AppScope/app.json5                  bundle id, version, app icon
build-profile.json5                 SDK level, products, modules
hvigorfile.ts, oh-package.json5     build entry points
entry/
  build-profile.json5               stageMode, obfuscation off
  module.json5                      ability, spotube:// scheme, permissions
  oh-package.json5
  obfuscation-rules.txt
  src/main/
    ets/
      entryability/EntryAbility.ets    service bootstrap, deep-link intake
      pages/    SplashPage LoginPage HomePage PlayerPage
      views/    HomeView SearchView LibraryView
      components/ TrackCard PlayerBar AlbumCard ArtistCard EmptyState
      models/   PlaybackTrack.ets
      services/ SpotifyAuthService SpotifyApiService
                YouTubeInnertubeService TrackResolver
                PlayerService CacheService KeystoreService
      utils/    pkce.ets query.ets duration.ets
    resources/base/
      element/  string.json color.json
      media/    placeholder icons
      profile/  main_pages.json
```

`SearchPage` and `LibraryPage` from the original scaffold were dropped as
standalone routes — they are tab views inside `HomePage`, which keeps their
state alive across tab switches.

## 6. Not yet verified

Everything below needs a device or emulator:

- **The Innertube parsers.** `parseSearchResults()` and `parseBestAudioStream()`
  walk the documented response shape. YouTube changes these structures
  regularly; expect field-name corrections on first run.
- **`cryptoFramework` API names.** `createMd`, `createRandom`, and
  `Base64Helper.encodeToStringSync` are used per the API 12+ documentation.
- **AVPlayer state machine.** The `initialized → prepared → playing` chain is
  driven from the `stateChange` callback. Whether `url` can be assigned without
  a preceding `reset()` varies by API level; the code always resets first.
- **`compatibleSdkVersion: "24"`.** DevEco may want the marketing version string.
- **Custom-scheme deep link delivery.** Both the in-app WebView intercept and the
  OS deep-link path are implemented, but neither has been exercised.

## 7. Next steps

In rough priority order:

1. **Compile it.** Install DevEco Studio, fix whatever the toolchain rejects.
   Expect ArkTS strict-mode complaints about types that TypeScript would accept.
2. **Test the Innertube parsers against live responses** and correct field names.
3. **Background playback.** Audio currently stops when the app is backgrounded.
   Needs `AVSession` + `ohos.permission.KEEP_BACKGROUND_RUNNING`, a
   `backgroundModes: ["audioPlayback"]` declaration in `module.json5`, and
   notification controls.
4. **HUKS-encrypt the stored tokens.**
5. **Detail pages** for albums, artists and playlists (currently they queue
   their tracks directly).
6. **Pagination.** Every list loads its first page only — no infinite scroll.
7. **Queue editing** — reorder and remove, not just jump.
8. **Downloads and local audio**, both absent.
