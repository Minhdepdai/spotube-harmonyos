/**
 * Resolves Spotify track metadata → YouTube stream URL.
 * Uses YouTube Innertube API (no Google SDK required).
 */

import http from '@ohos.net.http';

const INNERTUBE_API_KEY = 'AIzaSyAO_FJ2SlqU8Q4STEHLGCilw_Y9_11qcW8';
const INNERTUBE_URL = 'https://www.youtube.com/youtubei/v1';

interface InnertubeVideo {
  videoId: string;
  title: string;
  lengthSeconds: string;
}

export class YouTubeResolverService {
  private static instance: YouTubeResolverService;
  private cache: Map<string, string> = new Map();

  static getInstance(): YouTubeResolverService {
    if (!YouTubeResolverService.instance) {
      YouTubeResolverService.instance = new YouTubeResolverService();
    }
    return YouTubeResolverService.instance;
  }

  async resolveTrack(trackName: string, artistName: string, durationMs: number): Promise<string> {
    const cacheKey = `${trackName}::${artistName}`;
    if (this.cache.has(cacheKey)) {
      return this.cache.get(cacheKey)!;
    }

    const query = `${trackName} ${artistName} official audio`;
    const videoId = await this.searchYouTube(query, durationMs);
    const streamUrl = await this.getStreamUrl(videoId);

    this.cache.set(cacheKey, streamUrl);
    return streamUrl;
  }

  private async searchYouTube(query: string, durationMs: number): Promise<string> {
    const req = http.createHttp();
    const response = await req.request(
      `${INNERTUBE_URL}/search?key=${INNERTUBE_API_KEY}`,
      {
        method: http.RequestMethod.POST,
        header: { 'Content-Type': 'application/json' },
        extraData: JSON.stringify({
          query,
          context: {
            client: {
              clientName: 'ANDROID',
              clientVersion: '19.09.37',
              androidSdkVersion: 30,
            },
          },
        }),
      }
    );

    const data = JSON.parse(response.result as string);
    // Parse innertube response → pick best match by duration
    const videos = this.extractVideos(data);
    const durationSec = durationMs / 1000;
    const best = videos.find(v =>
      Math.abs(parseInt(v.lengthSeconds) - durationSec) < 10
    ) ?? videos[0];

    return best.videoId;
  }

  private extractVideos(data: object): InnertubeVideo[] {
    // TODO: parse innertube search response structure
    // Structure: data.contents.sectionListRenderer.contents[].itemSectionRenderer.contents[].videoRenderer
    return [];
  }

  private async getStreamUrl(videoId: string): Promise<string> {
    const req = http.createHttp();
    const response = await req.request(
      `${INNERTUBE_URL}/player?key=${INNERTUBE_API_KEY}`,
      {
        method: http.RequestMethod.POST,
        header: { 'Content-Type': 'application/json' },
        extraData: JSON.stringify({
          videoId,
          context: {
            client: {
              clientName: 'ANDROID',
              clientVersion: '19.09.37',
              androidSdkVersion: 30,
            },
          },
        }),
      }
    );

    const data = JSON.parse(response.result as string);
    // TODO: parse streamingData.adaptiveFormats → pick best audio format
    // Prefer: itag 251 (webm opus 160k) or itag 140 (m4a 128k)
    return '';
  }
}
