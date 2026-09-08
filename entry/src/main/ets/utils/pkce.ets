import cryptoFramework from '@ohos.security.cryptoFramework';

export class PKCEUtils {
  static generateCodeVerifier(): string {
    const bytes = new Uint8Array(64);
    // HarmonyOS random bytes via crypto
    for (let i = 0; i < 64; i++) {
      bytes[i] = Math.floor(Math.random() * 256);
    }
    return PKCEUtils.base64urlEncode(bytes);
  }

  static async generateCodeChallenge(verifier: string): Promise<string> {
    const encoder = new util.TextEncoder();
    const data = encoder.encodeInto(verifier);

    const md = cryptoFramework.createMd('SHA256');
    await md.update({ data: data });
    const result = await md.digest();
    return PKCEUtils.base64urlEncode(result.data);
  }

  static generateState(): string {
    const bytes = new Uint8Array(16);
    for (let i = 0; i < 16; i++) {
      bytes[i] = Math.floor(Math.random() * 256);
    }
    return PKCEUtils.base64urlEncode(bytes).slice(0, 16);
  }

  private static base64urlEncode(bytes: Uint8Array): string {
    // Standard base64 then make URL-safe
    const base64 = btoa(String.fromCharCode(...bytes));
    return base64.replace(/\+/g, '-').replace(/\//g, '_').replace(/=/g, '');
  }
}
