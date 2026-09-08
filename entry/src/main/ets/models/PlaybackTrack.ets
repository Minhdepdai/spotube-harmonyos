/**
 * Playback-facing track model.
 *
 * The player and UI only need a handful of fields, so Spotify payloads are
 * flattened into this shape at the boundary. That keeps the player free of any
 * dependency on the Web API response structure.
 */

import { SpotifyImage, SpotifyTrack } from '../services/SpotifyApiService';

export interface PlaybackTrack {
  id: string;
  name: string;
  artistName: string;
  albumName: string;
  durationMs: number;
  imageUrl: string;
  explicit: boolean;
}

/** Spotify returns images largest-first; pick the smallest that still covers the target. */
function pickImage(images: SpotifyImage[] | undefined, targetWidth: number): string {
  if (!images || images.length === 0) return '';

  const sorted = [...images].sort((a, b) => a.width - b.width);
  const fit = sorted.find(img => img.width >= targetWidth);
  return (fit ?? sorted[sorted.length - 1]).url;
}

export function toPlaybackTrack(track: SpotifyTrack, imageWidth: number = 300): PlaybackTrack {
  return {
    id: track.id,
    name: track.name,
    artistName: track.artists.map(a => a.name).join(', '),
    albumName: track.album?.name ?? '',
    durationMs: track.duration_ms,
    imageUrl: pickImage(track.album?.images, imageWidth),
    explicit: track.explicit,
  };
}

export function toPlaybackTracks(tracks: SpotifyTrack[], imageWidth: number = 300): PlaybackTrack[] {
  return tracks.filter(t => t && t.id).map(t => toPlaybackTrack(t, imageWidth));
}

/** Playlist and library endpoints wrap the track, and may hold nulls for removed songs. */
export function unwrapTracks(
  items: ({ track: SpotifyTrack } | null)[],
  imageWidth: number = 300,
): PlaybackTrack[] {
  return items
    .map(item => item?.track)
    .filter(track => !!track && !!track.id)
    .map(track => toPlaybackTrack(track as SpotifyTrack, imageWidth));
}
