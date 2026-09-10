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

function pickImage(images: SpotifyImage[] | undefined, targetWidth: number): string {
  if (!images || images.length === 0) return '';
  const sorted = [...images].sort((a: SpotifyImage, b: SpotifyImage) => a.width - b.width);
  const fit = sorted.find((img: SpotifyImage) => img.width >= targetWidth);
  return (fit ?? sorted[sorted.length - 1]).url;
}

export function toPlaybackTrack(track: SpotifyTrack, imageWidth: number = 300): PlaybackTrack {
  return {
    id: track.id,
    name: track.name,
    artistName: track.artists.map((a: { name: string }) => a.name).join(', '),
    albumName: track.album?.name ?? '',
    durationMs: track.duration_ms,
    imageUrl: pickImage(track.album?.images, imageWidth),
    explicit: track.explicit,
  };
}

export function toPlaybackTracks(tracks: SpotifyTrack[], imageWidth: number = 300): PlaybackTrack[] {
  return tracks.filter((t: SpotifyTrack) => t && t.id).map((t: SpotifyTrack) => toPlaybackTrack(t, imageWidth));
}

interface WrappedTrack {
  track: SpotifyTrack | null;
}

export function unwrapTracks(items: WrappedTrack[], imageWidth: number = 300): PlaybackTrack[] {
  return items
    .map((item: WrappedTrack) => item?.track)
    .filter((track: SpotifyTrack | null | undefined): track is SpotifyTrack => !!track && !!track.id)
    .map((track: SpotifyTrack) => toPlaybackTrack(track, imageWidth));
}
