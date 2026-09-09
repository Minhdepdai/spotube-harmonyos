/**
 * HUKS (Huawei Universal Keystore System) — AES-256-GCM encryption for sensitive data.
 *
 * Wraps token storage so even if preferences.db is extracted from a rooted device,
 * the ciphertext is useless without the HUKS-protected key.
 *
 * Key alias: "spotube_token_key"
 * Algorithm: AES-256-GCM (authenticated encryption)
 */

import huks from '@ohos.security.huks';
import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG = 'HuksService';
const DOMAIN = 0x0000;
const KEY_ALIAS = 'spotube_token_key';

export class HuksService {
  private static instance: HuksService;
  private initialized: boolean = false;

  static getInstance(): HuksService {
    if (!HuksService.instance) {
      HuksService.instance = new HuksService();
    }
    return HuksService.instance;
  }

  /**
   * Generate or retrieve the AES-256-GCM key.
   * Called once during app init. Idempotent — subsequent calls are no-ops.
   */
  async init(): Promise<void> {
    if (this.initialized) return;

    try {
      // Check if key exists
      const exists = await huks.isKeyItemExist(KEY_ALIAS);

      if (!exists) {
        // Generate new key
        const options: huks.HuksOptions = {
          properties: [
            { tag: huks.HuksTag.HUKS_TAG_ALGORITHM, value: huks.HuksKeyAlg.HUKS_ALG_AES },
            { tag: huks.HuksTag.HUKS_TAG_KEY_SIZE, value: 256 },
            { tag: huks.HuksTag.HUKS_TAG_PURPOSE, value: huks.HuksKeyPurpose.HUKS_KEY_PURPOSE_ENCRYPT | huks.HuksKeyPurpose.HUKS_KEY_PURPOSE_DECRYPT },
            { tag: huks.HuksTag.HUKS_TAG_DIGEST, value: huks.HuksKeyDigest.HUKS_DIGEST_NONE },
            { tag: huks.HuksTag.HUKS_TAG_PADDING, value: huks.HuksKeyPadding.HUKS_PADDING_NONE },
            { tag: huks.HuksTag.HUKS_TAG_BLOCK_MODE, value: huks.HuksCipherMode.HUKS_MODE_GCM },
            { tag: huks.HuksTag.HUKS_TAG_KEY_GENERATE_TYPE, value: huks.HuksKeyGenerateType.HUKS_KEY_GENERATE_RANDOM },
          ]
        };

        await huks.generateKeyItem(KEY_ALIAS, options);
        hilog.info(DOMAIN, TAG, 'HUKS key generated');
      } else {
        hilog.info(DOMAIN, TAG, 'HUKS key already exists');
      }

      this.initialized = true;
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'HUKS init failed: %{public}s', (err as Error).message);
      throw err;
    }
  }

  /**
   * Encrypt plaintext using AES-256-GCM.
   * Returns base64-encoded string: nonce (12 bytes) + ciphertext + tag.
   */
  async encrypt(plaintext: string): Promise<string> {
    if (!this.initialized) {
      throw new Error('HuksService not initialized');
    }

    try {
      // Generate random nonce (12 bytes for GCM)
      const nonce = crypto.getRandomValues(new Uint8Array(12));

      const options: huks.HuksOptions = {
        properties: [
          { tag: huks.HuksTag.HUKS_TAG_ALGORITHM, value: huks.HuksKeyAlg.HUKS_ALG_AES },
          { tag: huks.HuksTag.HUKS_TAG_KEY_SIZE, value: 256 },
          { tag: huks.HuksTag.HUKS_TAG_PURPOSE, value: huks.HuksKeyPurpose.HUKS_KEY_PURPOSE_ENCRYPT },
          { tag: huks.HuksTag.HUKS_TAG_DIGEST, value: huks.HuksKeyDigest.HUKS_DIGEST_NONE },
          { tag: huks.HuksTag.HUKS_TAG_PADDING, value: huks.HuksKeyPadding.HUKS_PADDING_NONE },
          { tag: huks.HuksTag.HUKS_TAG_BLOCK_MODE, value: huks.HuksCipherMode.HUKS_MODE_GCM },
          { tag: huks.HuksTag.HUKS_TAG_NONCE, value: nonce },
        ]
      };

      const plaintextBytes = new TextEncoder().encode(plaintext);
      const ciphertext = await huks.initSession(KEY_ALIAS, options)
        .then(session => session.updateSession(plaintextBytes))
        .then(session => session.finishSession());

      // Concatenate: nonce + ciphertext
      const combined = new Uint8Array(nonce.length + ciphertext.data.length);
      combined.set(nonce, 0);
      combined.set(ciphertext.data, nonce.length);

      // Base64 encode
      return btoa(String.fromCharCode(...combined));
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'encrypt failed: %{public}s', (err as Error).message);
      throw err;
    }
  }

  /**
   * Decrypt base64-encoded ciphertext (nonce + ciphertext + tag).
   * Returns plaintext string.
   */
  async decrypt(encoded: string): Promise<string> {
    if (!this.initialized) {
      throw new Error('HuksService not initialized');
    }

    try {
      // Decode base64
      const combined = Uint8Array.from(atob(encoded), c => c.charCodeAt(0));

      // Extract nonce (first 12 bytes)
      const nonce = combined.slice(0, 12);
      const ciphertext = combined.slice(12);

      const options: huks.HuksOptions = {
        properties: [
          { tag: huks.HuksTag.HUKS_TAG_ALGORITHM, value: huks.HuksKeyAlg.HUKS_ALG_AES },
          { tag: huks.HuksTag.HUKS_TAG_KEY_SIZE, value: 256 },
          { tag: huks.HuksTag.HUKS_TAG_PURPOSE, value: huks.HuksKeyPurpose.HUKS_KEY_PURPOSE_DECRYPT },
          { tag: huks.HuksTag.HUKS_TAG_DIGEST, value: huks.HuksKeyDigest.HUKS_DIGEST_NONE },
          { tag: huks.HuksTag.HUKS_TAG_PADDING, value: huks.HuksKeyPadding.HUKS_PADDING_NONE },
          { tag: huks.HuksTag.HUKS_TAG_BLOCK_MODE, value: huks.HuksCipherMode.HUKS_MODE_GCM },
          { tag: huks.HuksTag.HUKS_TAG_NONCE, value: nonce },
        ]
      };

      const plaintext = await huks.initSession(KEY_ALIAS, options)
        .then(session => session.updateSession(ciphertext))
        .then(session => session.finishSession());

      return new TextDecoder().decode(plaintext.data);
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'decrypt failed: %{public}s', (err as Error).message);
      throw err;
    }
  }

  /**
   * Delete the HUKS key. Used during logout or key rotation.
   */
  async deleteKey(): Promise<void> {
    try {
      const exists = await huks.isKeyItemExist(KEY_ALIAS);
      if (exists) {
        await huks.deleteKeyItem(KEY_ALIAS, {
          properties: []
        });
        hilog.info(DOMAIN, TAG, 'HUKS key deleted');
        this.initialized = false;
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'deleteKey failed: %{public}s', (err as Error).message);
    }
  }
}
