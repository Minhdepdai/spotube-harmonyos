/**
 * Spotify Web API v1 — complete service for SpotTube HarmonyOS.
 * Covers: search, tracks, albums, artists, playlists, library.
 */

import http from '@ohos.net.http';
import { SpotifyAuthService } from './SpotifyAuthService';

const BASE = 'https://api.spotify.com/v1';

// ── Types ──────────────────────────────────────────────────────────────────

export interface SpotifyImage {
  url: string;
  width: number;
  height: number;
}

export interface SpotifyArtistSimple {
  id: string;
  name: string;
}

export interface SpotifyAlbumSimple {
  id: string;
  name: string;
  album_type: string;
  release_date: string;
  images: SpotifyImage[];
  artists: SpotifyArtistSimple[];
}

export interface SpotifyTrack {
  id: string;
  name: string;
  duration_ms: number;
  explicit: boolean;
  popularity: number;
  preview_url: string | null;
  artists: SpotifyArtistSimple[];
  album: SpotifyAlbumSimple;
}

export interface SpotifyArtist {
  id: string;
  name: string;
  popularity: number;
  followers: { total: number };
  genres: string[];
  images: SpotifyImage[];
}

export interface SpotifyPlaylist {
  id: string;
  name: string;
  description: string;
  images: SpotifyImage[];
  owner: { display_name: string };
  tracks: { total: number };
}

export interface SpotifyUser {
  id: string;
  display_name: string;
  email: string;
  images: SpotifyImage[];
  product: string; // 'free' | 'premium'
}

export interface PagingObject<T> {
  items: T[];
  total: number;
  limit: number;
  offset: number;
  next: string | null;
}

export interface SearchResult {
  tracks?: PagingObject<SpotifyTrack>;
  albums?: PagingObject<SpotifyAlbumSimple>;
  artists?: PagingObject<SpotifyArtist>;
  playlists?: PagingObject<SpotifyPlaylist>;
}

// ── Service ────────────────────────────────────────────────────────────────

export class SpotifyApiService {
  private static instance: SpotifyApiService;
  private auth = SpotifyAuthService.getInstance();

  static getInstance(): SpotifyApiService {
    if (!SpotifyApiService.instance) {
      SpotifyApiService.instance = new SpotifyApiService();
    }
    return SpotifyApiService.instance;
  }

  private async get<T>(path: string, isRetry: boolean = false): Promise<T> {
    const token = await this.auth.getValidToken();
    const req = http.createHttp();
    try {
      const response = await req.request(`${BASE}${path}`, {
        method: http.RequestMethod.GET,
        header: {
          Authorization: `Bearer ${token}`,
          'Content-Type': 'application/json',
        },
      });

      // One retry only: refresh once on 401, then surface the failure. Without
      // this guard a persistently rejected token recurses until the stack dies.
      if (response.responseCode === 401 && !isRetry) {
        await this.auth.refreshAccessToken();
        return this.get<T>(path, true);
      }

      if (response.responseCode >= 400) {
        throw new Error(`Spotify API error ${response.responseCode}`);
      }

      if (!response.result) {
        throw new Error('Empty response from Spotify');
      }
      return JSON.parse(response.result) as T;
    } finally {
      req.destroy();
    }
  }

  // Search
  async search(
    query: string,
    types: ('track' | 'album' | 'artist' | 'playlist')[] = ['track'],
    limit: number = 20,
    offset: number = 0,
  ): Promise<SearchResult> {
    const q = encodeURIComponent(query);
    const type = types.join(',');
    return this.get<SearchResult>(`/search?q=${q}&type=${type}&limit=${limit}&offset=${offset}`);
  }

  // Tracks
  async getTrack(id: string): Promise<SpotifyTrack> {
    return this.get<SpotifyTrack>(`/tracks/${id}`);
  }

  async getTracks(ids: string[]): Promise<SpotifyTrack[]> {
    const result = await this.get<{ tracks: SpotifyTrack[] }>(`/tracks?ids=${ids.join(',')}`);
    return result.tracks;
  }

  // Library
  async getLikedTracks(limit: number = 50, offset: number = 0): Promise<PagingObject<{ track: SpotifyTrack; added_at: string }>> {
    return this.get(`/me/tracks?limit=${limit}&offset=${offset}`);
  }

  async likeTracks(ids: string[]): Promise<void> {
    const token = await this.auth.getValidToken();
    const req = http.createHttp();
    await req.request(`${BASE}/me/tracks`, {
      method: http.RequestMethod.PUT,
      header: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
      extraData: JSON.stringify({ ids }),
    });
    req.destroy();
  }

  async unlikeTracks(ids: string[]): Promise<void> {
    const token = await this.auth.getValidToken();
    const req = http.createHttp();
    await req.request(`${BASE}/me/tracks?ids=${ids.join(',')}`, {
      method: http.RequestMethod.DELETE,
      header: { Authorization: `Bearer ${token}` },
    });
    req.destroy();
  }

  // Albums
  async getAlbum(id: string): Promise<SpotifyAlbumSimple & { tracks: PagingObject<SpotifyTrack> }> {
    return this.get(`/albums/${id}`);
  }

  async getSavedAlbums(limit: number = 50, offset: number = 0): Promise<PagingObject<{ album: SpotifyAlbumSimple; added_at: string }>> {
    return this.get(`/me/albums?limit=${limit}&offset=${offset}`);
  }

  async getNewReleases(limit: number = 20): Promise<{ albums: PagingObject<SpotifyAlbumSimple> }> {
    return this.get(`/browse/new-releases?limit=${limit}`);
  }

  // Artists
  async getArtist(id: string): Promise<SpotifyArtist> {
    return this.get<SpotifyArtist>(`/artists/${id}`);
  }

  async getArtistTopTracks(id: string, market: string = 'US'): Promise<{ tracks: SpotifyTrack[] }> {
    return this.get(`/artists/${id}/top-tracks?market=${market}`);
  }

  async getArtistAlbums(id: string, limit: number = 20): Promise<PagingObject<SpotifyAlbumSimple>> {
    return this.get(`/artists/${id}/albums?limit=${limit}`);
  }

  async getRelatedArtists(id: string): Promise<{ artists: SpotifyArtist[] }> {
    return this.get(`/artists/${id}/related-artists`);
  }

  async getFollowedArtists(limit: number = 50): Promise<{ artists: PagingObject<SpotifyArtist> }> {
    return this.get(`/me/following?type=artist&limit=${limit}`);
  }

  // Playlists
  async getUserPlaylists(limit: number = 50, offset: number = 0): Promise<PagingObject<SpotifyPlaylist>> {
    return this.get(`/me/playlists?limit=${limit}&offset=${offset}`);
  }

  async getPlaylist(id: string): Promise<SpotifyPlaylist & { tracks: PagingObject<{ track: SpotifyTrack; added_at: string }> }> {
    return this.get(`/playlists/${id}`);
  }

  async getPlaylistTracks(id: string, limit: number = 50, offset: number = 0): Promise<PagingObject<{ track: SpotifyTrack; added_at: string }>> {
    return this.get(`/playlists/${id}/tracks?limit=${limit}&offset=${offset}`);
  }

  async getFeaturedPlaylists(limit: number = 20): Promise<{ playlists: PagingObject<SpotifyPlaylist> }> {
    return this.get(`/browse/featured-playlists?limit=${limit}`);
  }

  // User
  async getCurrentUser(): Promise<SpotifyUser> {
    return this.get<SpotifyUser>('/me');
  }

  async getTopTracks(timeRange: 'short_term' | 'medium_term' | 'long_term' = 'medium_term', limit: number = 50): Promise<PagingObject<SpotifyTrack>> {
    return this.get(`/me/top/tracks?time_range=${timeRange}&limit=${limit}`);
  }

  async getTopArtists(timeRange: 'short_term' | 'medium_term' | 'long_term' = 'medium_term', limit: number = 50): Promise<PagingObject<SpotifyArtist>> {
    return this.get(`/me/top/artists?time_range=${timeRange}&limit=${limit}`);
  }

  async getRecentlyPlayed(limit: number = 50): Promise<PagingObject<{ track: SpotifyTrack; played_at: string }>> {
    return this.get(`/me/player/recently-played?limit=${limit}`);
  }
}
