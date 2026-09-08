/**
 * Spotify OAuth PKCE flow for HarmonyOS.
 * Complete implementation with PKCE, token refresh, and Keystore persistence.
 */

import http from '@ohos.net.http';
import { PKCEUtils } from '../utils/pkce';
import { KeystoreService } from './KeystoreService';

export const SPOTIFY_CLIENT_ID = 'YOUR_SPOTIFY_CLIENT_ID';
const REDIRECT_URI = 'spotube://auth';
const TOKEN_ENDPOINT = 'https://accounts.spotify.com/api/token';
const AUTH_ENDPOINT = 'https://accounts.spotify.com/authorize';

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
}

export class SpotifyAuthService {
  private static instance: SpotifyAuthService;
  private keystore = KeystoreService.getInstance();
  private pendingVerifier: string = '';
  private pendingState: string = '';

  static getInstance(): SpotifyAuthService {
    if (!SpotifyAuthService.instance) {
      SpotifyAuthService.instance = new SpotifyAuthService();
    }
    return SpotifyAuthService.instance;
  }

  async buildAuthUrl(): Promise<string> {
    this.pendingVerifier = PKCEUtils.generateCodeVerifier();
    this.pendingState = PKCEUtils.generateState();
    const challenge = await PKCEUtils.generateCodeChallenge(this.pendingVerifier);

    const params = new URLSearchParams({
      client_id: SPOTIFY_CLIENT_ID,
      response_type: 'code',
      redirect_uri: REDIRECT_URI,
      scope: SPOTIFY_SCOPES,
      code_challenge_method: 'S256',
      code_challenge: challenge,
      state: this.pendingState,
    });

    return `${AUTH_ENDPOINT}?${params.toString()}`;
  }

  async handleCallback(callbackUrl: string): Promise<void> {
    const url = new URL(callbackUrl);
    const code = url.searchParams.get('code');
    const state = url.searchParams.get('state');
    const error = url.searchParams.get('error');

    if (error) throw new Error(`Spotify auth error: ${error}`);
    if (state !== this.pendingState) throw new Error('State mismatch — possible CSRF');
    if (!code) throw new Error('No auth code in callback');

    await this.exchangeCode(code);
  }

  private async exchangeCode(code: string): Promise<void> {
    const body = new URLSearchParams({
      grant_type: 'authorization_code',
      code,
      redirect_uri: REDIRECT_URI,
      client_id: SPOTIFY_CLIENT_ID,
      code_verifier: this.pendingVerifier,
    }).toString();

    const data = await this.postToken(body);
    await this.saveTokens(data);
    this.pendingVerifier = '';
    this.pendingState = '';
  }

  async refreshAccessToken(): Promise<void> {
    const refreshToken = this.keystore.getRefreshToken();
    if (!refreshToken) throw new Error('No refresh token stored');

    const body = new URLSearchParams({
      grant_type: 'refresh_token',
      refresh_token: refreshToken,
      client_id: SPOTIFY_CLIENT_ID,
    }).toString();

    const data = await this.postToken(body);
    await this.saveTokens(data);
  }

  async getValidToken(): Promise<string> {
    if (!this.keystore.isAuthenticated()) {
      throw new Error('Not authenticated');
    }
    // Refresh 60s before expiry
    if (Date.now() >= this.keystore.getExpiresAt() - 60_000) {
      await this.refreshAccessToken();
    }
    return this.keystore.getAccessToken();
  }

  isAuthenticated(): boolean {
    return this.keystore.isAuthenticated();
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
      const data = JSON.parse(response.result as string) as TokenResponse;
      if (data.error) throw new Error(`Token error: ${data.error}`);
      return data;
    } finally {
      req.destroy();
    }
  }

  private async saveTokens(data: TokenResponse): Promise<void> {
    const expiresAt = Date.now() + data.expires_in * 1000;
    await this.keystore.saveTokens(
      data.access_token,
      data.refresh_token ?? this.keystore.getRefreshToken(),
      expiresAt,
    );
  }
}
