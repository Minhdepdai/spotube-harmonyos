/**
 * YouTube Innertube API — no SDK, no API key registration required.
 * Mirrors youtube_explode_dart logic, ported to ArkTS.
 *
 * Client: ANDROID — gives direct stream URLs without JS signature solving.
 */

import http from '@ohos.net.http';
import { durationMatch } from '../utils/duration';

const INNERTUBE_BASE = 'https://www.youtube.com/youtubei/v1';

interface InnertubeClientContext {
  clientName: string;
  clientVersion: string;
  androidSdkVersion: number;
  hl: string;
  gl: string;
}

interface InnertubeContext {
  client: InnertubeClientContext;
}

interface InnertubeSearchBody {
  query: string;
}

interface InnertubePlayerBody {
  videoId: string;
}

const ANDROID_CONTEXT: InnertubeContext = {
  client: {
    clientName: 'ANDROID',
    clientVersion: '19.09.37',
    androidSdkVersion: 30,
    hl: 'en',
    gl: 'US',
  },
};

const PREFERRED_ITAGS: number[] = [251, 250, 140, 249];

/**
 * JSON.parse yields `object` in ArkTS, and direct `object → string/number`
 * casts are rejected. These helpers narrow via `typeof` instead.
 */
type JsonValue = string | number | boolean | object | null;

function asString(value: JsonValue | undefined): string | undefined {
  return typeof value === 'string' ? value : undefined;
}

function asNumber(value: JsonValue | undefined): number | undefined {
  return typeof value === 'number' ? value : undefined;
}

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

  private async postSearch(body: InnertubeSearchBody): Promise<Record<string, object>> {
    const req = http.createHttp();
    try {
      const response = await req.request(`${INNERTUBE_BASE}/search`, {
        method: http.RequestMethod.POST,
        header: {
          'Content-Type': 'application/json',
          'User-Agent': 'com.google.android.youtube/19.09.37 (Linux; U; Android 11)',
          'X-YouTube-Client-Name': '3',
          'X-YouTube-Client-Version': '19.09.37',
        },
        extraData: JSON.stringify({ context: ANDROID_CONTEXT, query: body.query }),
      });
      if (!response.result || typeof response.result !== 'string') {
        throw new Error('Empty response from YouTube');
      }
      return JSON.parse(response.result) as Record<string, object>;
    } finally {
      req.destroy();
    }
  }

  private async postPlayer(body: InnertubePlayerBody): Promise<Record<string, object>> {
    const req = http.createHttp();
    try {
      const response = await req.request(`${INNERTUBE_BASE}/player`, {
        method: http.RequestMethod.POST,
        header: {
          'Content-Type': 'application/json',
          'User-Agent': 'com.google.android.youtube/19.09.37 (Linux; U; Android 11)',
          'X-YouTube-Client-Name': '3',
          'X-YouTube-Client-Version': '19.09.37',
        },
        extraData: JSON.stringify({ context: ANDROID_CONTEXT, videoId: body.videoId }),
      });
      if (!response.result || typeof response.result !== 'string') {
        throw new Error('Empty response from YouTube');
      }
      return JSON.parse(response.result) as Record<string, object>;
    } finally {
      req.destroy();
    }
  }

  async search(query: string, targetDurationMs?: number): Promise<YouTubeSearchResult[]> {
    const data = await this.postSearch({ query: query });
    return this.parseSearchResults(data, targetDurationMs);
  }

  async getBestMatchVideoId(trackName: string, artistName: string, durationMs: number): Promise<string> {
    const query = `${trackName} ${artistName} audio`;
    const results = await this.search(query, durationMs);

    if (results.length === 0) {
      throw new Error(`No YouTube results for: ${query}`);
    }

    const topicMatch = results.find((r: YouTubeSearchResult) =>
      r.channelName.includes('- Topic') && durationMatch(durationMs, r.durationSec)
    );
    if (topicMatch) return topicMatch.videoId;

    const durationBest = results.find((r: YouTubeSearchResult) => durationMatch(durationMs, r.durationSec));
    return (durationBest ?? results[0]).videoId;
  }

  async getStreamUrl(videoId: string): Promise<YouTubeStreamInfo> {
    const data = await this.postPlayer({ videoId: videoId });
    return this.parseBestAudioStream(data, videoId);
  }

  async resolveTrack(trackName: string, artistName: string, durationMs: number): Promise<YouTubeStreamInfo> {
    const videoId = await this.getBestMatchVideoId(trackName, artistName, durationMs);
    return this.getStreamUrl(videoId);
  }

  private parseSearchResults(data: Record<string, object>, targetDurationMs?: number): YouTubeSearchResult[] {
    const results: YouTubeSearchResult[] = [];
    try {
      const contents = data['contents'] as Record<string, object> | undefined;
      if (!contents) return results;

      const sectionList = contents['sectionListRenderer'] as Record<string, object> | undefined;
      if (!sectionList) return results;

      const sections = sectionList['contents'] as object[] | undefined;
      if (!sections) return results;

      for (const section of sections) {
        const sectionObj = section as Record<string, object>;
        if (!sectionObj) continue;

        const itemSection = sectionObj['itemSectionRenderer'] as Record<string, object> | undefined;
        if (!itemSection) continue;

        const items = itemSection['contents'] as object[] | undefined;
        if (!items) continue;

        for (const item of items) {
          const itemObj = item as Record<string, object>;
          if (!itemObj) continue;

          const vr = itemObj['videoRenderer'] as Record<string, object> | undefined;
          if (!vr) continue;

          const videoId = asString(vr['videoId']);
          if (!videoId) continue;

          const titleObj = vr['title'] as Record<string, object> | undefined;
          if (!titleObj) continue;

          const titleRuns = titleObj['runs'] as object[] | undefined;
          if (!titleRuns || titleRuns.length === 0) continue;

          const titleRun = titleRuns[0] as Record<string, object>;
          const title = asString(titleRun['text']);
          if (!title) continue;

          const ownerText = vr['ownerText'] as Record<string, object> | undefined;
          const ownerRuns = ownerText?.['runs'] as object[] | undefined;
          let channelName = '';
          if (ownerRuns && ownerRuns.length > 0) {
            const ownerRun = ownerRuns[0] as Record<string, object>;
            channelName = asString(ownerRun['text']) ?? '';
          }

          const lengthTextObj = vr['lengthText'] as Record<string, object> | undefined;
          const lengthText = asString(lengthTextObj?.['simpleText']) ?? '0:00';
          const durationSec = this.parseDurationText(lengthText);

          results.push({ videoId: videoId, title: title, channelName: channelName, durationSec: durationSec });
        }
      }
    } catch (_) {
    }
    return results;
  }

  private parseBestAudioStream(data: Record<string, object>, videoId: string): YouTubeStreamInfo {
    const streamingData = data['streamingData'] as Record<string, object> | undefined;
    if (!streamingData) {
      throw new Error(`No streamingData for videoId: ${videoId}`);
    }

    const adaptiveFormats = streamingData['adaptiveFormats'] as object[] | undefined;
    if (!adaptiveFormats || adaptiveFormats.length === 0) {
      throw new Error(`No adaptiveFormats for videoId: ${videoId}`);
    }

    const audioFormats: Record<string, object>[] = [];
    for (const f of adaptiveFormats) {
      const fmt = f as Record<string, object>;
      if (!fmt) continue;
      const mimeType = asString(fmt['mimeType']);
      if (mimeType && mimeType.startsWith('audio/')) {
        audioFormats.push(fmt);
      }
    }

    for (const itag of PREFERRED_ITAGS) {
      for (const fmt of audioFormats) {
        const fmtItag = asNumber(fmt['itag']);
        const fmtUrl = asString(fmt['url']);
        if (fmtItag === itag && fmtUrl) {
          return {
            url: fmtUrl,
            mimeType: asString(fmt['mimeType']) ?? 'audio/mpeg',
            bitrate: asNumber(fmt['bitrate']) ?? 128000,
            itag: itag,
            videoId: videoId,
          };
        }
      }
    }

    let best: Record<string, object> | undefined;
    let bestBitrate = 0;
    for (const fmt of audioFormats) {
      const fmtUrl = asString(fmt['url']);
      const fmtBitrate = asNumber(fmt['bitrate']);
      if (fmtUrl && fmtBitrate && fmtBitrate > bestBitrate) {
        best = fmt;
        bestBitrate = fmtBitrate;
      }
    }

    if (!best) {
      throw new Error(`No usable audio stream for videoId: ${videoId}`);
    }

    return {
      url: asString(best['url']) ?? '',
      mimeType: asString(best['mimeType']) ?? 'audio/mpeg',
      bitrate: asNumber(best['bitrate']) ?? 128000,
      itag: asNumber(best['itag']) ?? 140,
      videoId: videoId,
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
