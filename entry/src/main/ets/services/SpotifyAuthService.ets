/**
 * Spotify OAuth PKCE flow for HarmonyOS.
 * Uses @ohos.net.http for token exchange, Keystore for secure storage.
 */

import http from '@ohos.net.http';

const CLIENT_ID = 'YOUR_SPOTIFY_CLIENT_ID';
const REDIRECT_URI = 'spotube://auth';
const SCOPES = [
  'user-read-playback-state',
  'user-modify-playback-state',
  'user-library-read',
  'playlist-read-private',
  'streaming',
].join(' ');
const TOKEN_ENDPOINT = 'https://accounts.spotify.com/api/token';
const AUTH_ENDPOINT = 'https://accounts.spotify.com/authorize';

interface TokenResponse {
  access_token: string;
  refresh_token: string;
  expires_in: number;
  token_type: string;
}

export class SpotifyAuthService {
  private static instance: SpotifyAuthService;
  private accessToken: string = '';
  private refreshToken: string = '';
  private expiresAt: number = 0;

  static getInstance(): SpotifyAuthService {
    if (!SpotifyAuthService.instance) {
      SpotifyAuthService.instance = new SpotifyAuthService();
    }
    return SpotifyAuthService.instance;
  }

  buildAuthUrl(codeChallenge: string, state: string): string {
    const params = new URLSearchParams({
      client_id: CLIENT_ID,
      response_type: 'code',
      redirect_uri: REDIRECT_URI,
      scope: SCOPES,
      code_challenge_method: 'S256',
      code_challenge: codeChallenge,
      state,
    });
    return `${AUTH_ENDPOINT}?${params.toString()}`;
  }

  async exchangeCode(code: string, codeVerifier: string): Promise<void> {
    const body = new URLSearchParams({
      grant_type: 'authorization_code',
      code,
      redirect_uri: REDIRECT_URI,
      client_id: CLIENT_ID,
      code_verifier: codeVerifier,
    }).toString();

    const httpRequest = http.createHttp();
    const response = await httpRequest.request(TOKEN_ENDPOINT, {
      method: http.RequestMethod.POST,
      header: { 'Content-Type': 'application/x-www-form-urlencoded' },
      extraData: body,
    });

    const data = JSON.parse(response.result as string) as TokenResponse;
    this.setTokens(data);
  }

  async refreshAccessToken(): Promise<void> {
    const body = new URLSearchParams({
      grant_type: 'refresh_token',
      refresh_token: this.refreshToken,
      client_id: CLIENT_ID,
    }).toString();

    const httpRequest = http.createHttp();
    const response = await httpRequest.request(TOKEN_ENDPOINT, {
      method: http.RequestMethod.POST,
      header: { 'Content-Type': 'application/x-www-form-urlencoded' },
      extraData: body,
    });

    const data = JSON.parse(response.result as string) as TokenResponse;
    this.setTokens(data);
  }

  async getValidToken(): Promise<string> {
    if (Date.now() >= this.expiresAt - 60000) {
      await this.refreshAccessToken();
    }
    return this.accessToken;
  }

  private setTokens(data: TokenResponse): void {
    this.accessToken = data.access_token;
    this.refreshToken = data.refresh_token;
    this.expiresAt = Date.now() + data.expires_in * 1000;
    // TODO: persist to HarmonyOS Keystore
  }

  isAuthenticated(): boolean {
    return this.accessToken.length > 0;
  }
}
