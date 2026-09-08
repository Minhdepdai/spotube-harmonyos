/**
 * Spotify metadata → YouTube audio stream.
 *
 * This is the piece that makes SpotTube work: the Spotify API supplies track
 * metadata but no playable audio, so every track is matched against YouTube and
 * played from there. Resolution is cached (see CacheService) because the lookup
 * costs two HTTP round-trips and the result stays valid for hours.
 */

import { hilog } from '@kit.PerformanceAnalysisKit';
import { CacheService } from './CacheService';
import { YouTubeInnertubeService, YouTubeStreamInfo } from './YouTubeInnertubeService';

const TAG = 'TrackResolver';
const DOMAIN = 0x0000;

export class TrackResolver {
  private static instance: TrackResolver;
  private cache = CacheService.getInstance();
  private yt = YouTubeInnertubeService.getInstance();
  /** Collapses duplicate lookups — a queue prefetch and a user tap can race. */
  private inFlight = new Map<string, Promise<YouTubeStreamInfo>>();

  static getInstance(): TrackResolver {
    if (!TrackResolver.instance) {
      TrackResolver.instance = new TrackResolver();
    }
    return TrackResolver.instance;
  }

  async resolve(
    trackId: string,
    trackName: string,
    artistName: string,
    durationMs: number,
  ): Promise<YouTubeStreamInfo> {
    const cached = await this.cache.getStream(trackId);
    if (cached) return cached;

    const pending = this.inFlight.get(trackId);
    if (pending) return pending;

    const promise = this.resolveFresh(trackId, trackName, artistName, durationMs)
      .finally(() => this.inFlight.delete(trackId));
    this.inFlight.set(trackId, promise);
    return promise;
  }

  /**
   * Force a fresh lookup, discarding any cached entry.
   *
   * Called when the player rejects a URL that had not yet hit its TTL — YouTube
   * can revoke a stream early, and replaying the dead URL would loop forever.
   */
  async revalidate(
    trackId: string,
    trackName: string,
    artistName: string,
    durationMs: number,
  ): Promise<YouTubeStreamInfo> {
    await this.cache.invalidate(trackId);
    this.inFlight.delete(trackId);

    const promise = this.resolveFresh(trackId, trackName, artistName, durationMs)
      .finally(() => this.inFlight.delete(trackId));
    this.inFlight.set(trackId, promise);
    return promise;
  }

  /**
   * Warm the cache for upcoming queue items without blocking playback.
   * Failures are logged and swallowed — a missed prefetch only means the
   * track resolves on demand later.
   */
  prefetch(trackId: string, trackName: string, artistName: string, durationMs: number): void {
    this.resolve(trackId, trackName, artistName, durationMs).catch((err: Error) => {
      hilog.warn(DOMAIN, TAG, 'prefetch failed for %{public}s: %{public}s', trackId, err.message);
    });
  }

  private async resolveFresh(
    trackId: string,
    trackName: string,
    artistName: string,
    durationMs: number,
  ): Promise<YouTubeStreamInfo> {
    const info = await this.yt.resolveTrack(trackName, artistName, durationMs);
    await this.cache.saveStream(trackId, info);
    hilog.info(
      DOMAIN, TAG,
      'resolved %{public}s → videoId=%{public}s itag=%{public}d',
      trackId, info.videoId, info.itag,
    );
    return info;
  }
}
