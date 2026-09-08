import preferences from '@ohos.data.preferences';

const STORE_NAME = 'spotube_cache';
const YT_URL_PREFIX = 'yt_url::';
const YT_URL_TTL_MS = 3 * 60 * 60 * 1000; // 3h — YouTube URLs expire

interface CachedUrl {
  url: string;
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

  async getYouTubeUrl(trackId: string): Promise<string | null> {
    if (!this.store) return null;
    const raw = await this.store.get(YT_URL_PREFIX + trackId, '') as string;
    if (!raw) return null;

    const cached = JSON.parse(raw) as CachedUrl;
    if (Date.now() - cached.savedAt > YT_URL_TTL_MS) {
      await this.store.delete(YT_URL_PREFIX + trackId);
      return null;
    }
    return cached.url;
  }

  async saveYouTubeUrl(trackId: string, url: string): Promise<void> {
    if (!this.store) return;
    const entry: CachedUrl = { url, savedAt: Date.now() };
    await this.store.put(YT_URL_PREFIX + trackId, JSON.stringify(entry));
    await this.store.flush();
  }

  async clearYouTubeCache(): Promise<void> {
    if (!this.store) return;
    await this.store.clear();
    await this.store.flush();
  }
}
