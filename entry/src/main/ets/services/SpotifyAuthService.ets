/**
 * Spotify OAuth PKCE flow for HarmonyOS.
 *
 * PKCE (no client secret) is required here: a mobile app can't keep a secret,
 * so the authorization code is bound to a per-request verifier instead.
 *
 * The verifier and state are persisted rather than held only in memory, so a
 * `spotube://auth` deep link that arrives after a cold start can still complete
 * the exchange.
 */

import http from '@ohos.net.http';
import { PKCEUtils } from '../utils/pkce';
import { buildQuery, parseQuery } from '../utils/query';
import { KeystoreService } from './KeystoreService';

const PLACEHOLDER_CLIENT_ID = 'c8454123e8eb465790cf62a466a5594a';

/**
 * Register an app at https://developer.spotify.com/dashboard, add
 * `spotube://auth` to its redirect URIs, and paste the client id here.
 * Until then isConfigured() is false and the UI shows setup guidance.
 */
export const SPOTIFY_CLIENT_ID = PLACEHOLDER_CLIENT_ID;
const REDIRECT_URI = 'spotube://auth';
const TOKEN_ENDPOINT = 'https://accounts.spotify.com/api/token';
const AUTH_ENDPOINT = 'https://accounts.spotify.com/authorize';

/** Refresh 60s early so a token can't expire mid-request. */
const REFRESH_MARGIN_MS = 60_000;

export const SPOTIFY_SCOPES = [
  'user-read-playback-state',
  'user-modify-playback-state',
  'user-read-currently-playing',
  'user-library-read',
  'user-library-modify',
  'user-read-private',
  'user-read-email',
  'user-top-read',
  'user-read-recently-played',
  'playlist-read-private',
  'playlist-read-collaborative',
  'playlist-modify-public',
  'playlist-modify-private',
  'streaming',
].join(' ');

interface TokenResponse {
  access_token: string;
  refresh_token?: string;
  expires_in: number;
  token_type: string;
  error?: string;
  error_description?: string;
}

export class SpotifyAuthService {
  private static instance: SpotifyAuthService;
  private keystore = KeystoreService.getInstance();
  /** Serialises refreshes — concurrent 401s must not burn the same token twice. */
  private refreshInFlight: Promise<void> | null = null;

  /**
   * Set by EntryAbility when the OS delivers a `spotube://auth` deep link to a
   * process that has no Web component to intercept it. SplashPage drains it.
   */
  static pendingCallback: string | null = null;

  static getInstance(): SpotifyAuthService {
    if (!SpotifyAuthService.instance) {
      SpotifyAuthService.instance = new SpotifyAuthService();
    }
    return SpotifyAuthService.instance;
  }

  async buildAuthUrl(): Promise<string> {
    const verifier = PKCEUtils.generateCodeVerifier();
    const state = PKCEUtils.generateState();
    const challenge = await PKCEUtils.generateCodeChallenge(verifier);
    await this.keystore.savePendingAuth(verifier, state);

    const params = buildQuery({
      client_id: SPOTIFY_CLIENT_ID,
      response_type: 'code',
      redirect_uri: REDIRECT_URI,
      scope: SPOTIFY_SCOPES,
      code_challenge_method: 'S256',
      code_challenge: challenge,
      state: state,
    });

    return `${AUTH_ENDPOINT}?${params}`;
  }

  async handleCallback(callbackUrl: string): Promise<void> {
    const query = parseQuery(callbackUrl);
    const code = query['code'] ?? '';
    const state = query['state'] ?? '';
    const error = query['error'] ?? '';

    if (error) throw new Error(`Spotify auth error: ${error}`);
    if (!state || state !== this.keystore.getPendingState()) {
      throw new Error('State mismatch — possible CSRF');
    }
    if (!code) throw new Error('No auth code in callback');

    await this.exchangeCode(code);
  }

  private async exchangeCode(code: string): Promise<void> {
    const verifier = this.keystore.getPendingVerifier();
    if (!verifier) {
      throw new Error('No pending PKCE verifier — restart sign-in');
    }

    const body = buildQuery({
      grant_type: 'authorization_code',
      code: code,
      redirect_uri: REDIRECT_URI,
      client_id: SPOTIFY_CLIENT_ID,
      code_verifier: verifier,
    });

    const data = await this.postToken(body);
    await this.saveTokens(data);
    await this.keystore.clearPendingAuth();
  }

  async refreshAccessToken(): Promise<void> {
    if (this.refreshInFlight) return this.refreshInFlight;

    this.refreshInFlight = this.doRefresh().finally(() => {
      this.refreshInFlight = null;
    });
    return this.refreshInFlight;
  }

  private async doRefresh(): Promise<void> {
    const refreshToken = this.keystore.getRefreshToken();
    if (!refreshToken) throw new Error('No refresh token stored');

    const body = buildQuery({
      grant_type: 'refresh_token',
      refresh_token: refreshToken,
      client_id: SPOTIFY_CLIENT_ID,
    });

    try {
      const data = await this.postToken(body);
      await this.saveTokens(data);
    } catch (err) {
      // invalid_grant means the refresh token was revoked or rotated out from
      // under us. Clear it so the UI drops back to login instead of looping.
      const message = (err as Error).message;
      if (message.includes('invalid_grant')) {
        this.keystore.clearTokens();
      }
      throw err;
    }
  }

  async getValidToken(): Promise<string> {
    if (!this.keystore.isAuthenticated()) {
      throw new Error('Not authenticated');
    }
    if (Date.now() >= this.keystore.getExpiresAt() - REFRESH_MARGIN_MS) {
      await this.refreshAccessToken();
    }
    return this.keystore.getAccessToken();
  }

  isAuthenticated(): boolean {
    return this.keystore.isAuthenticated();
  }

  /**
   * False until a real client id is compiled in. The UI uses this to show setup
   * guidance instead of surfacing opaque 400s from the token endpoint.
   */
  isConfigured(): boolean {
    return SPOTIFY_CLIENT_ID !== PLACEHOLDER_CLIENT_ID;
  }

  logout(): void {
    this.keystore.clearTokens();
  }

  private async postToken(body: string): Promise<TokenResponse> {
    const req = http.createHttp();
    try {
      const response = await req.request(TOKEN_ENDPOINT, {
        method: http.RequestMethod.POST,
        header: { 'Content-Type': 'application/x-www-form-urlencoded' },
        extraData: body,
      });
      if (!response.result) {
        throw new Error('Empty response from Spotify');
      }
      const data = JSON.parse(response.result) as TokenResponse;
      if (response.responseCode >= 400 || data.error) {
        throw new Error(`Token error: ${data.error ?? response.responseCode}`);
      }
      return data;
    } finally {
      req.destroy();
    }
  }

  private async saveTokens(data: TokenResponse): Promise<void> {
    if (!data.expires_in || isNaN(data.expires_in)) {
      throw new Error('Invalid expires_in from Spotify');
    }
    const expiresAt = Date.now() + data.expires_in * 1000;
    await this.keystore.saveTokens(
      data.access_token,
      // Spotify omits refresh_token on refresh; keep the one we already have.
      data.refresh_token ?? this.keystore.getRefreshToken(),
      expiresAt,
    );
  }
}
