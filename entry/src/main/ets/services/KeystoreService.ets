/**
 * Credential storage for Spotify tokens and in-flight PKCE state.
 *
 * Backed by `@ohos.data.preferences`, which HarmonyOS sandboxes per app. An
 * in-memory mirror is kept so the getters stay synchronous for the UI, while
 * every write goes to disk as well and survives a process restart.
 *
 * Tokens are encrypted with HUKS (AES-256-GCM) before persisting. The sandbox
 * already protects preferences.db, but HUKS hardens against rooted devices
 * that can read the file directly.
 */

import preferences from '@ohos.data.preferences';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { HuksService } from './HuksService';

const STORE_NAME = 'spotube_auth';
const TAG = 'KeystoreService';
const DOMAIN = 0x0000;

const K_ACCESS_TOKEN = 'access_token';
const K_REFRESH_TOKEN = 'refresh_token';
const K_EXPIRES_AT = 'expires_at';
const K_ENCRYPTED_TOKENS = 'encrypted_tokens';
const K_PENDING_VERIFIER = 'pending_verifier';
const K_PENDING_STATE = 'pending_state';

interface StoredTokens {
  accessToken: string;
  refreshToken: string;
}

export class KeystoreService {
  private static instance: KeystoreService;
  private store: preferences.Preferences | null = null;
  private memory: Record<string, string> = {};
  private huks = HuksService.getInstance();

  static getInstance(): KeystoreService {
    if (!KeystoreService.instance) {
      KeystoreService.instance = new KeystoreService();
    }
    return KeystoreService.instance;
  }

  async init(context: Context): Promise<void> {
    this.store = await preferences.getPreferences(context, STORE_NAME);

    try {
      const encrypted = await this.store.get(K_ENCRYPTED_TOKENS, '') as string;
      if (encrypted) {
        try {
          const decrypted = await this.huks.decrypt(encrypted);
          const tokens = JSON.parse(decrypted) as StoredTokens;
          this.memory[K_ACCESS_TOKEN] = tokens.accessToken;
          this.memory[K_REFRESH_TOKEN] = tokens.refreshToken;
        } catch (err) {
          hilog.warn(DOMAIN, TAG, 'HUKS decrypt failed, trying plaintext');
          this.memory[K_ACCESS_TOKEN] = await this.store.get(K_ACCESS_TOKEN, '') as string;
          this.memory[K_REFRESH_TOKEN] = await this.store.get(K_REFRESH_TOKEN, '') as string;
        }
      } else {
        this.memory[K_ACCESS_TOKEN] = await this.store.get(K_ACCESS_TOKEN, '') as string;
        this.memory[K_REFRESH_TOKEN] = await this.store.get(K_REFRESH_TOKEN, '') as string;
      }
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'init failed');
    }
  }

  getAccessToken(): string {
    return this.memory[K_ACCESS_TOKEN] ?? '';
  }

  getRefreshToken(): string {
    return this.memory[K_REFRESH_TOKEN] ?? '';
  }

  isAuthenticated(): boolean {
    return this.getAccessToken().length > 0;
  }

  async saveTokens(accessToken: string, refreshToken: string, expiresAt: number): Promise<void> {
    try {
      const encrypted = await this.huks.encrypt(JSON.stringify({ accessToken: accessToken, refreshToken: refreshToken }));
      await this.write(K_ENCRYPTED_TOKENS, encrypted);
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'HUKS encrypt failed, storing plaintext');
      await this.write(K_ACCESS_TOKEN, accessToken);
      await this.write(K_REFRESH_TOKEN, refreshToken);
    }
    await this.write(K_EXPIRES_AT, expiresAt.toString());
  }

  clearTokens(): void {
    this.memory[K_ACCESS_TOKEN] = '';
    this.memory[K_REFRESH_TOKEN] = '';
    this.memory[K_EXPIRES_AT] = '';
    this.memory[K_ENCRYPTED_TOKENS] = '';
    this.clearFromDisk();
  }

  async savePendingVerifier(verifier: string): Promise<void> {
    await this.write(K_PENDING_VERIFIER, verifier);
  }

  async getPendingVerifier(): Promise<string> {
    return await this.store?.get(K_PENDING_VERIFIER, '') as string ?? '';
  }

  async savePendingState(state: string): Promise<void> {
    await this.write(K_PENDING_STATE, state);
  }

  async getPendingState(): Promise<string> {
    return await this.store?.get(K_PENDING_STATE, '') as string ?? '';
  }

  async clearPendingState(): Promise<void> {
    if (!this.store) return;
    await this.store.delete(K_PENDING_VERIFIER);
    await this.store.delete(K_PENDING_STATE);
    await this.store.flush();
  }

  private async write(key: string, value: string): Promise<void> {
    this.memory[key] = value;
    if (!this.store) return;
    await this.store.put(key, value);
    await this.store.flush();
  }

  private async clearFromDisk(): Promise<void> {
    if (!this.store) return;
    await this.store.delete(K_ACCESS_TOKEN);
    await this.store.delete(K_REFRESH_TOKEN);
    await this.store.delete(K_EXPIRES_AT);
    await this.store.delete(K_ENCRYPTED_TOKENS);
    await this.store.delete(K_PENDING_VERIFIER);
    await this.store.delete(K_PENDING_STATE);
    await this.store.flush();
  }
}
