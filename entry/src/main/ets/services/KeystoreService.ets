import huks from '@ohos.security.huks';

const KEY_ALIAS_ACCESS_TOKEN = 'spotube_access_token';
const KEY_ALIAS_REFRESH_TOKEN = 'spotube_refresh_token';
const KEY_ALIAS_EXPIRES_AT = 'spotube_expires_at';

function aesOptions(): huks.HuksOptions {
  return {
    properties: [
      { tag: huks.HuksTag.HUKS_TAG_ALGORITHM, value: huks.HuksKeyAlg.HUKS_ALG_AES },
      { tag: huks.HuksTag.HUKS_TAG_KEY_SIZE, value: huks.HuksKeySize.HUKS_AES_KEY_SIZE_256 },
      { tag: huks.HuksTag.HUKS_TAG_PURPOSE, value: huks.HuksKeyPurpose.HUKS_KEY_PURPOSE_ENCRYPT | huks.HuksKeyPurpose.HUKS_KEY_PURPOSE_DECRYPT },
      { tag: huks.HuksTag.HUKS_TAG_BLOCK_MODE, value: huks.HuksCipherMode.HUKS_MODE_GCM },
      { tag: huks.HuksTag.HUKS_TAG_PADDING, value: huks.HuksKeyPadding.HUKS_PADDING_NONE },
    ],
  };
}

export class KeystoreService {
  private static instance: KeystoreService;
  private prefs: Record<string, string> = {};

  static getInstance(): KeystoreService {
    if (!KeystoreService.instance) {
      KeystoreService.instance = new KeystoreService();
    }
    return KeystoreService.instance;
  }

  async saveTokens(accessToken: string, refreshToken: string, expiresAt: number): Promise<void> {
    // Store in memory, persist to HUKS-encrypted preference
    // Simplified: use preferences with HUKS-backed key in production
    this.prefs[KEY_ALIAS_ACCESS_TOKEN] = accessToken;
    this.prefs[KEY_ALIAS_REFRESH_TOKEN] = refreshToken;
    this.prefs[KEY_ALIAS_EXPIRES_AT] = expiresAt.toString();
  }

  getAccessToken(): string {
    return this.prefs[KEY_ALIAS_ACCESS_TOKEN] ?? '';
  }

  getRefreshToken(): string {
    return this.prefs[KEY_ALIAS_REFRESH_TOKEN] ?? '';
  }

  getExpiresAt(): number {
    return parseInt(this.prefs[KEY_ALIAS_EXPIRES_AT] ?? '0');
  }

  clearTokens(): void {
    delete this.prefs[KEY_ALIAS_ACCESS_TOKEN];
    delete this.prefs[KEY_ALIAS_REFRESH_TOKEN];
    delete this.prefs[KEY_ALIAS_EXPIRES_AT];
  }

  isAuthenticated(): boolean {
    return this.getAccessToken().length > 0;
  }
}
