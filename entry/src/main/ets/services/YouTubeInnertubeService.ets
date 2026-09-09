/**
 * YouTube Innertube API — no SDK, no API key registration required.
 * Mirrors youtube_explode_dart logic, ported to ArkTS.
 *
 * Client: ANDROID — gives direct stream URLs without JS signature solving.
 */

import http from '@ohos.net.http';
import { durationMatch } from '../utils/duration';

const INNERTUBE_BASE = 'https://www.youtube.com/youtubei/v1';

// ANDROID client bypasses signature cipher — stream URLs are usable directly
const ANDROID_CONTEXT = {
  client: {
    clientName: 'ANDROID',
    clientVersion: '19.09.37',
    androidSdkVersion: 30,
    hl: 'en',
    gl: 'US',
  },
};

// Preferred audio itags in order: opus 160k, m4a 128k, opus 70k
const PREFERRED_ITAGS = [251, 140, 250, 249];

export interface YouTubeSearchResult {
  videoId: string;
  title: string;
  channelName: string;
  durationSec: number;
}

export interface YouTubeStreamInfo {
  url: string;
  mimeType: string;
  bitrate: number;
  itag: number;
  videoId: string;
}

export class YouTubeInnertubeService {
  private static instance: YouTubeInnertubeService;

  static getInstance(): YouTubeInnertubeService {
    if (!YouTubeInnertubeService.instance) {
      YouTubeInnertubeService.instance = new YouTubeInnertubeService();
    }
    return YouTubeInnertubeService.instance;
  }

  private async post(endpoint: string, body: object): Promise<object> {
    const req = http.createHttp();
    try {
      const response = await req.request(`${INNERTUBE_BASE}/${endpoint}`, {
        method: http.RequestMethod.POST,
        header: {
          'Content-Type': 'application/json',
          'User-Agent': 'com.google.android.youtube/19.09.37 (Linux; U; Android 11)',
          'X-YouTube-Client-Name': '3',
          'X-YouTube-Client-Version': '19.09.37',
        },
        extraData: JSON.stringify({ context: ANDROID_CONTEXT, ...body }),
      });
      return JSON.parse(response.result as string) as object;
    } finally {
      req.destroy();
    }
  }

  async search(query: string, targetDurationMs?: number): Promise<YouTubeSearchResult[]> {
    const data = await this.post('search', { query }) as Record<string, unknown>;
    return this.parseSearchResults(data, targetDurationMs);
  }

  async getBestMatchVideoId(trackName: string, artistName: string, durationMs: number): Promise<string> {
    const query = `${trackName} ${artistName} audio`;
    const results = await this.search(query, durationMs);

    if (results.length === 0) {
      throw new Error(`No YouTube results for: ${query}`);
    }

    // Pick best duration match, prefer results with "audio" or "topic" in channel
    const topicMatch = results.find(r =>
      r.channelName.includes('- Topic') && durationMatch(durationMs, r.durationSec)
    );
    if (topicMatch) return topicMatch.videoId;

    const durationBest = results.find(r => durationMatch(durationMs, r.durationSec));
    return (durationBest ?? results[0]).videoId;
  }

  async getStreamUrl(videoId: string): Promise<YouTubeStreamInfo> {
    const data = await this.post('player', { videoId }) as Record<string, unknown>;
    return this.parseBestAudioStream(data, videoId);
  }

  async resolveTrack(trackName: string, artistName: string, durationMs: number): Promise<YouTubeStreamInfo> {
    const videoId = await this.getBestMatchVideoId(trackName, artistName, durationMs);
    return this.getStreamUrl(videoId);
  }

  // ── Parsers ──────────────────────────────────────────────────────────────

  private parseSearchResults(data: Record<string, unknown>, targetDurationMs?: number): YouTubeSearchResult[] {
    const results: YouTubeSearchResult[] = [];
    try {
      const contents = (data['contents'] as Record<string, unknown>);
      const sectionList = (contents['sectionListRenderer'] as Record<string, unknown>);
      const sections = sectionList['contents'] as unknown[];

      for (const section of sections) {
        const itemSection = (section as Record<string, unknown>)['itemSectionRenderer'] as Record<string, unknown>;
        if (!itemSection) continue;

        const items = itemSection['contents'] as unknown[];
        for (const item of items) {
          const vr = (item as Record<string, unknown>)['videoRenderer'] as Record<string, unknown>;
          if (!vr) continue;

          const videoId = vr['videoId'] as string;
          const titleRuns = ((vr['title'] as Record<string, unknown>)['runs'] as unknown[]);
          const title = (titleRuns[0] as Record<string, unknown>)['text'] as string;

          const channelRuns = ((vr['ownerText'] as Record<string, unknown>)?.['runs'] as unknown[]) ?? [];
          const channelName = channelRuns.length > 0
            ? (channelRuns[0] as Record<string, unknown>)['text'] as string
            : '';

          const lengthText = (vr['lengthText'] as Record<string, unknown>)?.['simpleText'] as string ?? '0:00';
          const durationSec = this.parseDurationText(lengthText);

          if (videoId && title) {
            results.push({ videoId, title, channelName, durationSec });
          }
        }
      }
    } catch (_) {
      // Innertube structure changes — return empty, caller handles
    }
    return results;
  }

  private parseBestAudioStream(data: Record<string, unknown>, videoId: string): YouTubeStreamInfo {
    const streamingData = data['streamingData'] as Record<string, unknown>;
    if (!streamingData) {
      throw new Error(`No streamingData for videoId: ${videoId}`);
    }

    const adaptiveFormats = streamingData['adaptiveFormats'] as unknown[];
    if (!adaptiveFormats?.length) {
      throw new Error(`No adaptiveFormats for videoId: ${videoId}`);
    }

    // Filter audio-only, sort by preferred itag order
    const audioFormats = adaptiveFormats
      .map(f => f as Record<string, unknown>)
      .filter(f => (f['mimeType'] as string)?.startsWith('audio/'));

    for (const itag of PREFERRED_ITAGS) {
      const fmt = audioFormats.find(f => f['itag'] === itag);
      if (fmt?.['url']) {
        return {
          url: fmt['url'] as string,
          mimeType: fmt['mimeType'] as string,
          bitrate: fmt['bitrate'] as number,
          itag,
          videoId,
        };
      }
    }

    // Fallback: pick highest bitrate audio
    const best = audioFormats
      .filter(f => f['url'] && typeof f['bitrate'] === 'number')
      .sort((a, b) => (b['bitrate'] as number) - (a['bitrate'] as number))[0];

    if (!best || !best['url']) {
      throw new Error(`No usable audio stream for videoId: ${videoId}`);
    }

    return {
      url: best['url'] as string,
      mimeType: (best['mimeType'] as string) ?? 'audio/mpeg',
      bitrate: (best['bitrate'] as number) ?? 128000,
      itag: (best['itag'] as number) ?? 140,
      videoId,
    };
  }

  private parseDurationText(text: string): number {
    const parts = text.split(':').map(Number);
    if (parts.some(isNaN)) return 0;
    if (parts.length === 2) return parts[0] * 60 + parts[1];
    if (parts.length === 3) return parts[0] * 3600 + parts[1] * 60 + parts[2];
    return 0;
  }
}
