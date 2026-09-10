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
  images: SpotifyImage[];
  release_date: string;
  total_tracks: number;
  artists: SpotifyArtistSimple[];
}

export interface SpotifyArtist {
  id: string;
  name: string;
  images: SpotifyImage[];
  followers: { total: number };
  genres: string[];
  popularity: number;
}

export interface SpotifyTrack {
  id: string;
  name: string;
  duration_ms: number;
  explicit: boolean;
  artists: SpotifyArtistSimple[];
  album: SpotifyAlbumSimple;
  track_number: number;
  disc_number: number;
  is_local: boolean;
}

export interface SpotifyPlaylist {
  id: string;
  name: string;
  description: string;
  images: SpotifyImage[];
  owner: { display_name: string };
  tracks: { total: number };
  public: boolean;
  collaborative: boolean;
}

export interface SpotifyUser {
  id: string;
  display_name: string;
  images: SpotifyImage[];
  product: string;
}

export interface PagingObject<T> {
  items: T[];
  total: number;
  limit: number;
  offset: number;
  next: string | null;
  previous: string | null;
}

export interface RecentlyPlayedItem {
  track: SpotifyTrack;
  played_at: string;
}

export interface FeaturedPlaylistsResponse {
  playlists: PagingObject<SpotifyPlaylist>;
}

// ── HTTP helpers ───────────────────────────────────────────────────────────

interface HttpResponse {
  responseCode: number;
  result: string | object | ArrayBuffer | null;
}

interface HttpRequestOptions {
  method: http.RequestMethod;
  header: Record<string, string>;
  extraData: string;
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

  private async request<T>(method: http.RequestMethod, path: string, body?: string): Promise<T> {
    const token = this.auth.getAccessToken();
    if (!token) {
      throw new Error('Not authenticated');
    }

    const req = http.createHttp();
    try {
      const options: HttpRequestOptions = {
        method: method,
        header: {
          'Authorization': `Bearer ${token}`,
          'Content-Type': 'application/json',
        },
        extraData: body ?? '',
      };

      const response: HttpResponse = await req.request(`${BASE}${path}`, options) as HttpResponse;

      if (response.responseCode === 401) {
        await this.auth.refreshAccessToken();
        const newToken = this.auth.getAccessToken();
        if (!newToken) {
          throw new Error('Token refresh failed');
        }
        options.header['Authorization'] = `Bearer ${newToken}`;
        const retryResponse: HttpResponse = await req.request(`${BASE}${path}`, options) as HttpResponse;
        if (retryResponse.responseCode >= 400) {
          throw new Error(`Spotify API error ${retryResponse.responseCode}`);
        }
        if (!retryResponse.result || typeof retryResponse.result !== 'string') {
          throw new Error('Empty response from Spotify');
        }
        return JSON.parse(retryResponse.result) as T;
      }

      if (response.responseCode >= 400) {
        throw new Error(`Spotify API error ${response.responseCode}`);
      }

      if (!response.result || typeof response.result !== 'string') {
        throw new Error('Empty response from Spotify');
      }
      return JSON.parse(response.result) as T;
    } finally {
      req.destroy();
    }
  }

  // ── Search ────────────────────────────────────────────────────────────

  async searchTracks(query: string, limit: number = 20, offset: number = 0): Promise<PagingObject<SpotifyTrack>> {
    return this.request(http.RequestMethod.GET, `/search?q=${encodeURIComponent(query)}&type=track&limit=${limit}&offset=${offset}`);
  }

  async searchAlbums(query: string, limit: number = 20, offset: number = 0): Promise<PagingObject<SpotifyAlbumSimple>> {
    return this.request(http.RequestMethod.GET, `/search?q=${encodeURIComponent(query)}&type=album&limit=${limit}&offset=${offset}`);
  }

  async searchArtists(query: string, limit: number = 20, offset: number = 0): Promise<PagingObject<SpotifyArtist>> {
    return this.request(http.RequestMethod.GET, `/search?q=${encodeURIComponent(query)}&type=artist&limit=${limit}&offset=${offset}`);
  }

  async searchPlaylists(query: string, limit: number = 20, offset: number = 0): Promise<PagingObject<SpotifyPlaylist>> {
    return this.request(http.RequestMethod.GET, `/search?q=${encodeURIComponent(query)}&type=playlist&limit=${limit}&offset=${offset}`);
  }

  // ── Tracks ─────────────────────────────────────────────────────────────

  async getTrack(trackId: string): Promise<SpotifyTrack> {
    return this.request(http.RequestMethod.GET, `/tracks/${trackId}`);
  }

  async getTracks(trackIds: string[]): Promise<SpotifyTrack[]> {
    const ids = trackIds.join(',');
    const result = await this.request<{ tracks: SpotifyTrack[] }>(http.RequestMethod.GET, `/tracks?ids=${ids}`);
    return result.tracks;
  }

  // ── Albums ─────────────────────────────────────────────────────────────

  async getAlbum(albumId: string): Promise<SpotifyAlbumSimple & { tracks: PagingObject<SpotifyTrack> }> {
    return this.request(http.RequestMethod.GET, `/albums/${albumId}`);
  }

  async getAlbumTracks(albumId: string, limit: number = 50, offset: number = 0): Promise<PagingObject<SpotifyTrack>> {
    return this.request(http.RequestMethod.GET, `/albums/${albumId}/tracks?limit=${limit}&offset=${offset}`);
  }

  // ── Artists ────────────────────────────────────────────────────────────

  async getArtist(artistId: string): Promise<SpotifyArtist> {
    return this.request(http.RequestMethod.GET, `/artists/${artistId}`);
  }

  async getArtistTopTracks(artistId: string, market: string = 'US'): Promise<SpotifyTrack[]> {
    const result = await this.request<{ tracks: SpotifyTrack[] }>(http.RequestMethod.GET, `/artists/${artistId}/top-tracks?market=${market}`);
    return result.tracks;
  }

  async getArtistAlbums(artistId: string, limit: number = 20, offset: number = 0): Promise<PagingObject<SpotifyAlbumSimple>> {
    return this.request(http.RequestMethod.GET, `/artists/${artistId}/albums?limit=${limit}&offset=${offset}`);
  }

  async getRelatedArtists(artistId: string): Promise<SpotifyArtist[]> {
    const result = await this.request<{ artists: SpotifyArtist[] }>(http.RequestMethod.GET, `/artists/${artistId}/related-artists`);
    return result.artists;
  }

  // ── Playlists ─────────────────────────────────────────────────────────

  async getPlaylist(playlistId: string): Promise<SpotifyPlaylist> {
    return this.request(http.RequestMethod.GET, `/playlists/${playlistId}`);
  }

  async getPlaylistTracks(playlistId: string, limit: number = 50, offset: number = 0): Promise<PagingObject<{ track: SpotifyTrack | null }>> {
    return this.request(http.RequestMethod.GET, `/playlists/${playlistId}/tracks?limit=${limit}&offset=${offset}`);
  }

  // ── Library ────────────────────────────────────────────────────────────

  async getSavedAlbums(limit: number = 20, offset: number = 0): Promise<PagingObject<{ album: SpotifyAlbumSimple }>> {
    return this.request(http.RequestMethod.GET, `/me/albums?limit=${limit}&offset=${offset}`);
  }

  async getSavedTracks(limit: number = 50, offset: number = 0): Promise<PagingObject<{ track: SpotifyTrack }>> {
    return this.request(http.RequestMethod.GET, `/me/tracks?limit=${limit}&offset=${offset}`);
  }

  async getFollowedArtists(limit: number = 20): Promise<PagingObject<SpotifyArtist>> {
    const result = await this.request<{ artists: PagingObject<SpotifyArtist> }>(http.RequestMethod.GET, `/me/following?type=artist&limit=${limit}`);
    return result.artists;
  }

  async getUserPlaylists(limit: number = 20, offset: number = 0): Promise<PagingObject<SpotifyPlaylist>> {
    return this.request(http.RequestMethod.GET, `/me/playlists?limit=${limit}&offset=${offset}`);
  }

  async saveTrack(trackId: string): Promise<void> {
    await this.request(http.RequestMethod.PUT, `/me/tracks?ids=${trackId}`);
  }

  async removeTrack(trackId: string): Promise<void> {
    await this.request(http.RequestMethod.DELETE, `/me/tracks?ids=${trackId}`);
  }

  async checkSavedTracks(trackIds: string[]): Promise<boolean[]> {
    const result = await this.request<boolean[]>(http.RequestMethod.GET, `/me/tracks/contains?ids=${trackIds.join(',')}`);
    return result;
  }

  // ── Browse ─────────────────────────────────────────────────────────────

  async getNewReleases(limit: number = 20, offset: number = 0): Promise<PagingObject<SpotifyAlbumSimple>> {
    const result = await this.request<{ albums: PagingObject<SpotifyAlbumSimple> }>(http.RequestMethod.GET, `/browse/new-releases?limit=${limit}&offset=${offset}`);
    return result.albums;
  }

  async getFeaturedPlaylists(limit: number = 20): Promise<FeaturedPlaylistsResponse> {
    return this.request(http.RequestMethod.GET, `/browse/featured-playlists?limit=${limit}`);
  }

  // ── User ───────────────────────────────────────────────────────────────

  async getCurrentUser(): Promise<SpotifyUser> {
    return this.request(http.RequestMethod.GET, '/me');
  }

  async getTopTracks(timeRange: string = 'medium_term', limit: number = 50): Promise<PagingObject<SpotifyTrack>> {
    return this.request(http.RequestMethod.GET, `/me/top/tracks?time_range=${timeRange}&limit=${limit}`);
  }

  async getTopArtists(timeRange: string = 'medium_term', limit: number = 50): Promise<PagingObject<SpotifyArtist>> {
    return this.request(http.RequestMethod.GET, `/me/top/artists?time_range=${timeRange}&limit=${limit}`);
  }

  async getRecentlyPlayed(limit: number = 50): Promise<PagingObject<RecentlyPlayedItem>> {
    return this.request(http.RequestMethod.GET, `/me/player/recently-played?limit=${limit}`);
  }
}
