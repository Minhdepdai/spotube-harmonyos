/**
 * Credential storage for Spotify tokens and in-flight PKCE state.
 *
 * Backed by `@ohos.data.preferences`, which HarmonyOS sandboxes per app. An
 * in-memory mirror is kept so the getters stay synchronous for the UI, while
 * every write goes to disk as well and survives a process restart.
 *
 * TODO(security): wrap the values in a HUKS-generated AES-256-GCM key before
 * persisting. The sandbox makes this a hardening step rather than a hole, but
 * a rooted device reads preferences directly.
 */

import preferences from '@ohos.data.preferences';

const STORE_NAME = 'spotube_auth';

const K_ACCESS_TOKEN = 'access_token';
const K_REFRESH_TOKEN = 'refresh_token';
const K_EXPIRES_AT = 'expires_at';
const K_PENDING_VERIFIER = 'pending_verifier';
const K_PENDING_STATE = 'pending_state';

export class KeystoreService {
  private static instance: KeystoreService;
  private store: preferences.Preferences | null = null;
  private memory: Record<string, string> = {};

  static getInstance(): KeystoreService {
    if (!KeystoreService.instance) {
      KeystoreService.instance = new KeystoreService();
    }
    return KeystoreService.instance;
  }

  /** Must be called from EntryAbility.onCreate before any token access. */
  async init(context: Context): Promise<void> {
    this.store = await preferences.getPreferences(context, STORE_NAME);
    this.memory[K_ACCESS_TOKEN] = await this.store.get(K_ACCESS_TOKEN, '') as string;
    this.memory[K_REFRESH_TOKEN] = await this.store.get(K_REFRESH_TOKEN, '') as string;
    this.memory[K_EXPIRES_AT] = await this.store.get(K_EXPIRES_AT, '0') as string;
    this.memory[K_PENDING_VERIFIER] = await this.store.get(K_PENDING_VERIFIER, '') as string;
    this.memory[K_PENDING_STATE] = await this.store.get(K_PENDING_STATE, '') as string;
  }

  async saveTokens(accessToken: string, refreshToken: string, expiresAt: number): Promise<void> {
    await this.write(K_ACCESS_TOKEN, accessToken);
    await this.write(K_REFRESH_TOKEN, refreshToken);
    await this.write(K_EXPIRES_AT, expiresAt.toString());
  }

  /**
   * Parked so a cold-start deep link can still finish the exchange — the
   * verifier only lives in RAM otherwise, and losing it invalidates the code.
   */
  async savePendingAuth(verifier: string, state: string): Promise<void> {
    await this.write(K_PENDING_VERIFIER, verifier);
    await this.write(K_PENDING_STATE, state);
  }

  async clearPendingAuth(): Promise<void> {
    await this.write(K_PENDING_VERIFIER, '');
    await this.write(K_PENDING_STATE, '');
  }

  getAccessToken(): string {
    return this.memory[K_ACCESS_TOKEN] ?? '';
  }

  getRefreshToken(): string {
    return this.memory[K_REFRESH_TOKEN] ?? '';
  }

  getExpiresAt(): number {
    return parseInt(this.memory[K_EXPIRES_AT] ?? '0');
  }

  getPendingVerifier(): string {
    return this.memory[K_PENDING_VERIFIER] ?? '';
  }

  getPendingState(): string {
    return this.memory[K_PENDING_STATE] ?? '';
  }

  clearTokens(): void {
    this.memory[K_ACCESS_TOKEN] = '';
    this.memory[K_REFRESH_TOKEN] = '';
    this.memory[K_EXPIRES_AT] = '0';
    this.clearFromDisk();
  }

  isAuthenticated(): boolean {
    return this.getAccessToken().length > 0;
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
    await this.store.delete(K_PENDING_VERIFIER);
    await this.store.delete(K_PENDING_STATE);
    await this.store.flush();
  }
}
