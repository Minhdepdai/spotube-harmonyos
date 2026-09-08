/**
 * Persistence for resolved YouTube stream URLs.
 *
 * googlevideo URLs expire on YouTube's side (typically a few hours), so every
 * entry is stamped and dropped once it goes stale. Storing the whole stream
 * descriptor — not just the URL — keeps the itag/mimeType available for the
 * player without a second network round-trip.
 */

import preferences from '@ohos.data.preferences';
import { YouTubeStreamInfo } from './YouTubeInnertubeService';

const STORE_NAME = 'spotube_cache';
const STREAM_PREFIX = 'yt_stream::';
const STREAM_TTL_MS = 3 * 60 * 60 * 1000; // 3h — YouTube URLs expire

interface CachedStream {
  info: YouTubeStreamInfo;
  savedAt: number;
}

export class CacheService {
  private static instance: CacheService;
  private store: preferences.Preferences | null = null;

  static getInstance(): CacheService {
    if (!CacheService.instance) {
      CacheService.instance = new CacheService();
    }
    return CacheService.instance;
  }

  async init(context: Context): Promise<void> {
    this.store = await preferences.getPreferences(context, STORE_NAME);
  }

  async getStream(trackId: string): Promise<YouTubeStreamInfo | null> {
    if (!this.store) return null;

    const raw = await this.store.get(STREAM_PREFIX + trackId, '') as string;
    if (!raw) return null;

    let cached: CachedStream;
    try {
      cached = JSON.parse(raw) as CachedStream;
    } catch (_) {
      // Corrupt entry from an older schema version — drop and re-resolve.
      await this.store.delete(STREAM_PREFIX + trackId);
      return null;
    }

    if (Date.now() - cached.savedAt > STREAM_TTL_MS) {
      await this.store.delete(STREAM_PREFIX + trackId);
      return null;
    }
    return cached.info;
  }

  async saveStream(trackId: string, info: YouTubeStreamInfo): Promise<void> {
    if (!this.store) return;
    const entry: CachedStream = { info, savedAt: Date.now() };
    await this.store.put(STREAM_PREFIX + trackId, JSON.stringify(entry));
    await this.store.flush();
  }

  /** Drop one track — used when the player hits a dead URL before its TTL. */
  async invalidate(trackId: string): Promise<void> {
    if (!this.store) return;
    await this.store.delete(STREAM_PREFIX + trackId);
    await this.store.flush();
  }

  async clear(): Promise<void> {
    if (!this.store) return;
    await this.store.clear();
    await this.store.flush();
  }
}
