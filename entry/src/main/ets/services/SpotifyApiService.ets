/**
 * Spotify Web API wrapper for HarmonyOS.
 * All calls go through SpotifyAuthService for token management.
 */

import http from '@ohos.net.http';
import { SpotifyAuthService } from './SpotifyAuthService';

const BASE_URL = 'https://api.spotify.com/v1';

export interface SpotifyTrack {
  id: string;
  name: string;
  duration_ms: number;
  artists: { id: string; name: string }[];
  album: {
    id: string;
    name: string;
    images: { url: string; width: number; height: number }[];
  };
}

export interface SpotifySearchResult {
  tracks: { items: SpotifyTrack[] };
}

export class SpotifyApiService {
  private static instance: SpotifyApiService;
  private auth = SpotifyAuthService.getInstance();

  static getInstance(): SpotifyApiService {
    if (!SpotifyApiService.instance) {
      SpotifyApiService.instance = new SpotifyApiService();
    }
    return SpotifyApiService.instance;
  }

  private async get<T>(path: string): Promise<T> {
    const token = await this.auth.getValidToken();
    const req = http.createHttp();
    const response = await req.request(`${BASE_URL}${path}`, {
      method: http.RequestMethod.GET,
      header: { Authorization: `Bearer ${token}` },
    });
    return JSON.parse(response.result as string) as T;
  }

  async search(query: string, types: string[] = ['track']): Promise<SpotifySearchResult> {
    const q = encodeURIComponent(query);
    const type = types.join(',');
    return this.get<SpotifySearchResult>(`/search?q=${q}&type=${type}&limit=20`);
  }

  async getTrack(id: string): Promise<SpotifyTrack> {
    return this.get<SpotifyTrack>(`/tracks/${id}`);
  }

  async getLikedTracks(offset: number = 0): Promise<{ items: { track: SpotifyTrack }[] }> {
    return this.get(`/me/tracks?limit=50&offset=${offset}`);
  }

  async getPlaylists(): Promise<{ items: { id: string; name: string }[] }> {
    return this.get('/me/playlists?limit=50');
  }

  async getPlaylistTracks(playlistId: string): Promise<{ items: { track: SpotifyTrack }[] }> {
    return this.get(`/playlists/${playlistId}/tracks`);
  }
}
