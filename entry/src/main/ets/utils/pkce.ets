/**
 * PKCE primitives (RFC 7636) for the Spotify authorization-code flow.
 *
 * Two HarmonyOS specifics worth noting:
 *   - Randomness comes from cryptoFramework's CSPRNG, never Math.random(). A
 *     predictable verifier defeats the entire point of PKCE.
 *   - There is no `btoa` in the ArkTS runtime; base64 goes through util.Base64Helper.
 */

import cryptoFramework from '@ohos.security.cryptoFramework';
import util from '@ohos.util';

/** RFC 7636 allows 43–128 characters; 64 bytes lands at 86. */
const VERIFIER_BYTES = 64;
const STATE_BYTES = 16;

export class PKCEUtils {
  static generateCodeVerifier(): string {
    return PKCEUtils.base64urlEncode(PKCEUtils.randomBytes(VERIFIER_BYTES));
  }

  static async generateCodeChallenge(verifier: string): Promise<string> {
    const data = new util.TextEncoder().encodeInto(verifier);

    const md = cryptoFramework.createMd('SHA256');
    await md.update({ data });
    const digest = await md.digest();

    return PKCEUtils.base64urlEncode(digest.data);
  }

  static generateState(): string {
    return PKCEUtils.base64urlEncode(PKCEUtils.randomBytes(STATE_BYTES));
  }

  private static randomBytes(length: number): Uint8Array {
    return cryptoFramework.createRandom().generateRandomSync(length).data;
  }

  /** Standard base64, then the three URL-safe substitutions. */
  private static base64urlEncode(bytes: Uint8Array): string {
    const base64 = new util.Base64Helper().encodeToStringSync(bytes);
    return base64.replace(/\+/g, '-').replace(/\//g, '_').replace(/=/g, '');
  }
}
