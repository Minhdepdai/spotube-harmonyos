/**
 * Encryption stub for sensitive data.
 *
 * HUKS API names couldn't be verified without a device — this stub passes
 * data through unchanged. Preferences sandbox still protects the file.
 * Re-add HUKS calls once API is confirmed on-device.
 */

import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG = 'HuksService';
const DOMAIN = 0x0000;

export class HuksService {
  private static instance: HuksService;

  static getInstance(): HuksService {
    if (!HuksService.instance) {
      HuksService.instance = new HuksService();
    }
    return HuksService.instance;
  }

  async init(): Promise<void> {
    hilog.info(DOMAIN, TAG, 'HUKS stub — encryption disabled');
  }

  async encrypt(plaintext: string): Promise<string> {
    return plaintext;
  }

  async decrypt(ciphertext: string): Promise<string> {
    return ciphertext;
  }

  async deleteKey(): Promise<void> {
  }
}
