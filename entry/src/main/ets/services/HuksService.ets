/**
 * HUKS (Huawei Universal Keystore System) — AES-256-GCM encryption for sensitive data.
 *
 * Wraps token storage so even if preferences.db is extracted from a rooted device,
 * the ciphertext is useless without the HUKS-protected key.
 */

import huks from '@ohos.security.huks';
import util from '@ohos.util';
import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG = 'HuksService';
const DOMAIN = 0x0000;
const KEY_ALIAS = 'spotube_token_key';

interface HuksProperty {
  tag: number;
  value: number | Uint8Array;
}

interface HuksOptions {
  properties: HuksProperty[];
}

export class HuksService {
  private static instance: HuksService;
  private initialized: boolean = false;

  static getInstance(): HuksService {
    if (!HuksService.instance) {
      HuksService.instance = new HuksService();
    }
    return HuksService.instance;
  }

  async init(): Promise<void> {
    if (this.initialized) return;

    try {
      const exists = await huks.isKeyItemExist(KEY_ALIAS, { properties: [] });
      if (!exists) {
        const options: HuksOptions = {
          properties: [
            { tag: huks.HuksTag.HUKS_TAG_ALGORITHM, value: huks.HuksKeyAlgorithm.HUKS_ALGO_AES },
            { tag: huks.HuksTag.HUKS_TAG_KEY_SIZE, value: huks.HuksKeySize.HUKS_AES_KEY_SIZE_256 },
            { tag: huks.HuksTag.HUKS_TAG_PURPOSE, value: huks.HuksKeyPurpose.HUKS_KEY_PURPOSE_ENCRYPT | huks.HuksKeyPurpose.HUKS_KEY_PURPOSE_DECRYPT },
            { tag: huks.HuksTag.HUKS_TAG_MODE, value: huks.HuksCipherMode.HUKS_MODE_GCM },
            { tag: huks.HuksTag.HUKS_TAG_PADDING, value: huks.HuksKeyPadding.HUKS_PADDING_NONE },
            { tag: huks.HuksTag.HUKS_TAG_AUTH_TAG_LENGTH, value: 128 },
          ]
        };
        await huks.generateKeyItem(KEY_ALIAS, options);
        hilog.info(DOMAIN, TAG, 'HUKS key generated');
      }
      this.initialized = true;
      hilog.info(DOMAIN, TAG, 'HuksService initialized');
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'HUKS init failed');
      throw new Error('HUKS initialization failed');
    }
  }

  async encrypt(plaintext: string): Promise<string> {
    if (!this.initialized) {
      throw new Error('HuksService not initialized');
    }

    try {
      const textEncoder = new util.TextEncoder();
      const input = textEncoder.encodeInto(plaintext);

      const options: HuksOptions = {
        properties: [
          { tag: huks.HuksTag.HUKS_TAG_ALGORITHM, value: huks.HuksKeyAlgorithm.HUKS_ALGO_AES },
          { tag: huks.HuksTag.HUKS_TAG_KEY_SIZE, value: huks.HuksKeySize.HUKS_AES_KEY_SIZE_256 },
          { tag: huks.HuksTag.HUKS_TAG_PURPOSE, value: huks.HuksKeyPurpose.HUKS_KEY_PURPOSE_ENCRYPT },
          { tag: huks.HuksTag.HUKS_TAG_MODE, value: huks.HuksCipherMode.HUKS_MODE_GCM },
          { tag: huks.HuksTag.HUKS_TAG_PADDING, value: huks.HuksKeyPadding.HUKS_PADDING_NONE },
          { tag: huks.HuksTag.HUKS_TAG_AUTH_TAG_LENGTH, value: 128 },
        ]
      };

      const session = await huks.initSession(KEY_ALIAS, options);
      const updateResult = await huks.updateSession(session.sessionId, { data: input.buffer });
      const finishResult = await huks.finishSession(session.sessionId, { data: updateResult.data });

      const base64Helper = new util.Base64Helper();
      return base64Helper.encodeToStringSync(new Uint8Array(finishResult.data));
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'encrypt failed');
      throw new Error('Encryption failed');
    }
  }

  async decrypt(ciphertext: string): Promise<string> {
    if (!this.initialized) {
      throw new Error('HuksService not initialized');
    }

    try {
      const base64Helper = new util.Base64Helper();
      const input = base64Helper.decodeSync(ciphertext);

      const options: HuksOptions = {
        properties: [
          { tag: huks.HuksTag.HUKS_TAG_ALGORITHM, value: huks.HuksKeyAlgorithm.HUKS_ALGO_AES },
          { tag: huks.HuksTag.HUKS_TAG_KEY_SIZE, value: huks.HuksKeySize.HUKS_AES_KEY_SIZE_256 },
          { tag: huks.HuksTag.HUKS_TAG_PURPOSE, value: huks.HuksKeyPurpose.HUKS_KEY_PURPOSE_DECRYPT },
          { tag: huks.HuksTag.HUKS_TAG_MODE, value: huks.HuksCipherMode.HUKS_MODE_GCM },
          { tag: huks.HuksTag.HUKS_TAG_PADDING, value: huks.HuksKeyPadding.HUKS_PADDING_NONE },
          { tag: huks.HuksTag.HUKS_TAG_AUTH_TAG_LENGTH, value: 128 },
        ]
      };

      const session = await huks.initSession(KEY_ALIAS, options);
      const updateResult = await huks.updateSession(session.sessionId, { data: input.buffer });
      const finishResult = await huks.finishSession(session.sessionId, { data: updateResult.data });

      const textDecoder = new util.TextDecoder();
      return textDecoder.decodeWithStream(new Uint8Array(finishResult.data));
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'decrypt failed');
      throw new Error('Decryption failed');
    }
  }

  async deleteKey(): Promise<void> {
    try {
      const exists = await huks.isKeyItemExist(KEY_ALIAS, { properties: [] });
      if (exists) {
        await huks.deleteKeyItem(KEY_ALIAS, { properties: [] });
        this.initialized = false;
        hilog.info(DOMAIN, TAG, 'HUKS key deleted');
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'deleteKey failed');
    }
  }
}
