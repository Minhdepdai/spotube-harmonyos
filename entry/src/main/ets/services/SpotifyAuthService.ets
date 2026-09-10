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

/** PKCE public client — no secret, safe to embed in a mobile binary. */
export const SPOTIFY_CLIENT_ID = 'c8454123e8eb465790cf62a466a5594a';

const AUTH_URL = 'https://accounts.spotify.com/authorize';
const TOKEN_URL = 'https://accounts.spotify.com/api/token';
const REDIRECT_URI = 'spotube://auth';
const SCOPE = [
  'user-read-private',
  'user-read-email',
  'user-library-read',
  'user-library-modify',
  'user-top-read',
  'user-read-recently-played',
  'playlist-read-private',
  'playlist-read-collaborative',
].join(' ');

interface TokenResponse {
  access_token: string;
  refresh_token?: string;
  expires_in: number;
  token_type: string;
  error?: string;
  error_description?: string;
}

interface HttpResponse {
  responseCode: number;
  result: string | object | ArrayBuffer | null;
}

export class SpotifyAuthService {
  private static instance: SpotifyAuthService;
  private keystore = KeystoreService.getInstance();

  /** Set by EntryAbility when a deep-link callback arrives before the UI is up. */
  static pendingCallback: string | null = null;

  static getInstance(): SpotifyAuthService {
    if (!SpotifyAuthService.instance) {
      SpotifyAuthService.instance = new SpotifyAuthService();
    }
    return SpotifyAuthService.instance;
  }

  /** Guards the views until a client ID is filled in; empty means unconfigured. */
  isConfigured(): boolean {
    return SPOTIFY_CLIENT_ID.trim().length > 0;
  }

  isAuthenticated(): boolean {
    return this.keystore.isAuthenticated();
  }

  getAccessToken(): string {
    return this.keystore.getAccessToken();
  }

  getRefreshToken(): string {
    return this.keystore.getRefreshToken();
  }

  async buildAuthUrl(): Promise<string> {
    const verifier = await PKCEUtils.generateCodeVerifier();
    const challenge = await PKCEUtils.generateCodeChallenge(verifier);
    const state = PKCEUtils.generateState();

    await this.keystore.savePendingVerifier(verifier);
    await this.keystore.savePendingState(state);

    const params: Record<string, string> = {};
    params['client_id'] = SPOTIFY_CLIENT_ID;
    params['response_type'] = 'code';
    params['redirect_uri'] = REDIRECT_URI;
    params['scope'] = SCOPE;
    params['code_challenge_method'] = 'S256';
    params['code_challenge'] = challenge;
    params['state'] = state;

    return `${AUTH_URL}?${buildQuery(params)}`;
  }

  async handleCallback(callbackUrl: string): Promise<void> {
    const query = parseQuery(callbackUrl);
    const error = query['error'] ?? '';
    if (error) {
      throw new Error(`Spotify auth error: ${error}`);
    }

    const state = query['state'] ?? '';
    const savedState = await this.keystore.getPendingState();
    if (state !== savedState) {
      throw new Error('State mismatch — possible CSRF');
    }

    const code = query['code'] ?? '';
    if (!code) {
      throw new Error('No auth code in callback');
    }

    const verifier = await this.keystore.getPendingVerifier();
    if (!verifier) {
      throw new Error('No pending PKCE verifier — restart sign-in');
    }

    const data = await this.exchangeCode(code, verifier);
    await this.saveTokens(data);
    await this.keystore.clearPendingState();
  }

  async refreshAccessToken(): Promise<void> {
    const refreshToken = this.keystore.getRefreshToken();
    if (!refreshToken) {
      throw new Error('No refresh token stored');
    }

    const data = await this.exchangeRefreshToken(refreshToken);
    await this.saveTokens(data);
  }

  logout(): void {
    this.keystore.clearTokens();
  }

  private async exchangeCode(code: string, verifier: string): Promise<TokenResponse> {
    const params: Record<string, string> = {};
    params['grant_type'] = 'authorization_code';
    params['code'] = code;
    params['redirect_uri'] = REDIRECT_URI;
    params['client_id'] = SPOTIFY_CLIENT_ID;
    params['code_verifier'] = verifier;
    return this.postToken(buildQuery(params));
  }

  private async exchangeRefreshToken(refreshToken: string): Promise<TokenResponse> {
    const params: Record<string, string> = {};
    params['grant_type'] = 'refresh_token';
    params['refresh_token'] = refreshToken;
    params['client_id'] = SPOTIFY_CLIENT_ID;
    return this.postToken(buildQuery(params));
  }

  private async postToken(body: string): Promise<TokenResponse> {
    const req = http.createHttp();
    try {
      const response: HttpResponse = await req.request(TOKEN_URL, {
        method: http.RequestMethod.POST,
        header: { 'Content-Type': 'application/x-www-form-urlencoded' },
        extraData: body,
      }) as HttpResponse;

      if (!response.result || typeof response.result !== 'string') {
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
      data.refresh_token ?? this.keystore.getRefreshToken(),
      expiresAt,
    );
  }
}
