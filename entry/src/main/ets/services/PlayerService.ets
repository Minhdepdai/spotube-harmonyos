/**
 * Audio playback: queue + AVPlayer state machine + stream resolution.
 *
 * Singleton — one player for the whole app, so audio keeps running while the
 * UI navigates between pages.
 *
 * AVPlayer is driven by its own state machine rather than a linear await chain:
 * assigning `url` emits `initialized`, which must be followed by prepare(),
 * which emits `prepared`, which must be followed by play(). `url` may only be
 * assigned from the `idle` state, so switching tracks always goes through
 * reset() first.
 */

import media from '@ohos.multimedia.media';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { PlaybackTrack } from '../models/PlaybackTrack';
import { TrackResolver } from './TrackResolver';
import { YouTubeStreamInfo } from './YouTubeInnertubeService';

const TAG = 'PlayerService';
const DOMAIN = 0x0000;

export enum PlayerState {
  IDLE = 'IDLE',
  RESOLVING = 'RESOLVING', // matching the track against YouTube
  BUFFERING = 'BUFFERING', // prepared, waiting on the network stream
  PLAYING = 'PLAYING',
  PAUSED = 'PAUSED',
  COMPLETED = 'COMPLETED',
  ERROR = 'ERROR',
}

export enum RepeatMode {
  OFF = 'OFF',
  ALL = 'ALL',
  ONE = 'ONE',
}

type Unsubscribe = () => void;

export class PlayerService {
  private static instance: PlayerService;
  private player: media.AVPlayer | null = null;
  private resolver = TrackResolver.getInstance();

  private queue: PlaybackTrack[] = [];
  private index: number = -1;
  /** Bumped on every load so a slow resolve can't clobber a newer selection. */
  private loadToken: number = 0;
  /** One free retry per track — YouTube revokes URLs before their cache TTL. */
  private retriedCurrent: boolean = false;
  private lastPrefetchedIndex: number = -1;

  private _state: PlayerState = PlayerState.IDLE;
  private _positionMs: number = 0;
  private _durationMs: number = 0;
  private _bufferedMs: number = 0;
  private _repeat: RepeatMode = RepeatMode.OFF;
  private _shuffle: boolean = false;

  private stateListeners: ((state: PlayerState) => void)[] = [];
  private positionListeners: ((positionMs: number) => void)[] = [];
  private trackListeners: ((track: PlaybackTrack | null) => void)[] = [];
  private errorListeners: ((message: string) => void)[] = [];
  private queueListeners: ((queue: PlaybackTrack[], index: number) => void)[] = [];

  static getInstance(): PlayerService {
    if (!PlayerService.instance) {
      PlayerService.instance = new PlayerService();
    }
    return PlayerService.instance;
  }

  async init(): Promise<void> {
    if (this.player) return;
    this.player = await media.createAVPlayer();
    this.bindEvents(this.player);
  }

  private async ensurePlayer(): Promise<media.AVPlayer> {
    if (!this.player) await this.init();
    if (!this.player) {
      throw new Error('Player initialization failed');
    }
    return this.player;
  }

  private bindEvents(player: media.AVPlayer): void {
    player.on('stateChange', (state: string) => {
      switch (state) {
        case 'initialized':
          // URL accepted — prepare() moves us to 'prepared'.
          player.prepare().catch((err: BusinessError) => this.handleAvError(err));
          break;

        case 'prepared':
          this._durationMs = player.duration;
          this.setState(PlayerState.BUFFERING);
          player.play().catch((err: BusinessError) => this.handleAvError(err));
          break;

        case 'playing':
          this.retriedCurrent = false;
          this.setState(PlayerState.PLAYING);
          this.prefetchUpcoming();
          break;

        case 'paused':
          this.setState(PlayerState.PAUSED);
          break;

        case 'completed':
          this.setState(PlayerState.COMPLETED);
          this.handleCompleted();
          break;

        case 'stopped':
        case 'idle':
          this._positionMs = 0;
          this.setState(PlayerState.IDLE);
          break;

        case 'error':
          this.setState(PlayerState.ERROR);
          break;
      }
    });

    player.on('timeUpdate', (time: number) => {
      this._positionMs = time;
      this.positionListeners.forEach(cb => cb(time));
    });

    player.on('durationUpdate', (duration: number) => {
      this._durationMs = duration;
    });

    // bufferedUpdate not available in API 24

    player.on('error', (err: BusinessError) => {
      this.handleAvError(err);
    });
  }

  // ── Queue control ────────────────────────────────────────────────────────

  /** Replace the queue and start at `startIndex`. */
  async playQueue(tracks: PlaybackTrack[], startIndex: number = 0): Promise<void> {
    if (tracks.length === 0) return;
    this.queue = [...tracks];
    this.lastPrefetchedIndex = -1;
    this.emitQueue();
    await this.loadAt(startIndex);
  }

  /** Replace the queue with a single track. */
  async playTrack(track: PlaybackTrack): Promise<void> {
    await this.playQueue([track], 0);
  }

  addToQueue(tracks: PlaybackTrack[]): void {
    if (tracks.length === 0) return;
    const wasEmpty = this.queue.length === 0;
    this.queue = [...this.queue, ...tracks];
    this.emitQueue();
    if (wasEmpty) this.loadAt(0);
  }

  setQueue(tracks: PlaybackTrack[], index: number): void {
    if (tracks.length === 0) {
      this.stop();
      this.queue = [];
      this.index = -1;
    } else {
      this.queue = [...tracks];
      this.index = Math.max(0, Math.min(index, tracks.length - 1));
    }
    this.lastPrefetchedIndex = -1;
    this.emitQueue();
  }

  /** Jump to an arbitrary position in the current queue. */
  async playIndex(index: number): Promise<void> {
    await this.loadAt(index);
  }

  async next(): Promise<void> {
    const target = this.nextIndex();
    if (target < 0) {
      await this.stop();
      return;
    }
    await this.loadAt(target);
  }

  async previous(): Promise<void> {
    // Past 3s in, "previous" restarts the current track — standard behaviour.
    if (this._positionMs > 3000) {
      await this.seekTo(0);
      return;
    }
    if (this.index > 0) {
      await this.loadAt(this.index - 1);
    } else {
      await this.seekTo(0);
    }
  }

  async togglePlayPause(): Promise<void> {
    const player = this.player;
    if (!player) return;

    switch (this._state) {
      case PlayerState.PLAYING:
        await player.pause();
        break;
      case PlayerState.PAUSED:
      case PlayerState.COMPLETED:
        player.play().catch((err: BusinessError) => this.handleAvError(err));
        break;
      case PlayerState.IDLE:
      case PlayerState.ERROR:
        if (this.index >= 0) await this.loadAt(this.index);
        break;
      default:
        // RESOLVING / BUFFERING — a load is already in flight.
        break;
    }
  }

  async seekTo(positionMs: number): Promise<void> {
    const player = this.player;
    if (!player || this._durationMs === 0) return;
    const clamped = Math.max(0, Math.min(positionMs, this._durationMs));
    await player.seek(clamped);
  }

  async stop(): Promise<void> {
    this.loadToken++; // cancel any in-flight resolve
    const player = this.player;
    if (!player) return;
    if (player.state !== 'idle' && player.state !== 'released') {
      await player.reset();
    }
    this._positionMs = 0;
    this._durationMs = 0;
    this.setState(PlayerState.IDLE);
  }

  /** Tear down for app exit — AVPlayer holds a hardware decoder. */
  async release(): Promise<void> {
    await this.stop();
    const player = this.player;
    this.player = null;
    if (player) {
      player.off('stateChange');
      player.off('timeUpdate');
      player.off('durationUpdate');
      // bufferedUpdate not available in API 24
      player.off('error');
      await player.release();
    }
  }

  async setVolume(volume: number): Promise<void> {
    const player = this.player;
    if (!player) return;
    await player.setVolume(Math.max(0, Math.min(volume, 1)));
  }

  setRepeat(mode: RepeatMode): void {
    this._repeat = mode;
  }

  cycleRepeat(): RepeatMode {
    const order = [RepeatMode.OFF, RepeatMode.ALL, RepeatMode.ONE];
    const nextMode = order[(order.indexOf(this._repeat) + 1) % order.length];
    this._repeat = nextMode;
    return nextMode;
  }

  setShuffle(enabled: boolean): void {
    this._shuffle = enabled;
  }

  // ── Load pipeline ────────────────────────────────────────────────────────

  private async loadAt(index: number): Promise<void> {
    if (index < 0 || index >= this.queue.length) return;

    const token = ++this.loadToken;
    this.index = index;
    this.retriedCurrent = false;
    this._positionMs = 0;
    this._durationMs = 0;
    this._bufferedMs = 0;
    this.emitCurrentTrack();
    this.setState(PlayerState.RESOLVING);

    const track = this.queue[index];
    try {
      const info = await this.resolver.resolve(
        track.id, track.name, track.artistName, track.durationMs,
      );
      if (token !== this.loadToken) return; // a newer selection superseded this one
      await this.startStream(info);
    } catch (err) {
      if (token !== this.loadToken) return;
      this.fail((err as Error).message, track);
    }
  }

  private async startStream(info: YouTubeStreamInfo): Promise<void> {
    if (!info.url) {
      throw new Error('Invalid stream URL');
    }
    const player = await this.ensurePlayer();
    // `url` is only assignable from idle; reset() returns us there.
    if (player.state !== 'idle') {
      await player.reset();
    }
    player.url = info.url; // → 'initialized' → prepare → 'prepared' → play
  }

  /**
   * A dead stream URL is the common failure here: YouTube revokes googlevideo
   * URLs well before the 3h cache TTL. Retry once with a fresh resolution
   * before surfacing an error to the user.
   */
  private async retryCurrent(): Promise<void> {
    const track = this.current;
    if (!track) return;

    const token = ++this.loadToken;
    this.setState(PlayerState.RESOLVING);
    hilog.info(DOMAIN, TAG, 'revalidating dead stream for %{public}s', track.id);

    try {
      const info = await this.resolver.revalidate(
        track.id, track.name, track.artistName, track.durationMs,
      );
      if (token !== this.loadToken) return;
      await this.startStream(info);
    } catch (err) {
      if (token !== this.loadToken) return;
      this.fail((err as Error).message, track);
    }
  }

  private handleAvError(err: BusinessError): void {
    hilog.error(DOMAIN, TAG, 'AVPlayer error %{public}d: %{public}s', err.code, err.message);

    if (this.current && !this.retriedCurrent) {
      this.retriedCurrent = true;
      this.retryCurrent().catch((e: Error) => {
        hilog.error(DOMAIN, TAG, 'retry failed: %{public}s', e.message);
      });
      return;
    }
    this.fail(err.message, this.current);
  }

  private fail(message: string, track: PlaybackTrack | null): void {
    hilog.error(DOMAIN, TAG, 'playback failed for %{public}s: %{public}s', track?.id ?? '?', message);
    this.setState(PlayerState.ERROR);
    this.errorListeners.forEach(cb => cb(message));
  }

  private handleCompleted(): void {
    if (this._repeat === RepeatMode.ONE && this.index >= 0) {
      // Rewind before resuming — play() from 'completed' alone is unreliable.
      this.seekTo(0).then(() => {
        this.player?.play().catch((err: BusinessError) => this.handleAvError(err));
      });
      return;
    }

    const target = this.nextIndex();
    if (target < 0) {
      this.setState(PlayerState.IDLE);
      return;
    }
    this.loadAt(target);
  }

  private nextIndex(): number {
    if (this.queue.length === 0) return -1;

    if (this._shuffle) {
      if (this.queue.length === 1) {
        return this._repeat === RepeatMode.OFF ? -1 : 0;
      }
      let pick = this.index;
      while (pick === this.index) {
        pick = Math.floor(Math.random() * this.queue.length);
      }
      return pick;
    }

    if (this.index + 1 < this.queue.length) return this.index + 1;
    return this._repeat === RepeatMode.ALL ? 0 : -1;
  }

  /** Warm the cache for the upcoming track so the gap between songs is short. */
  private prefetchUpcoming(): void {
    const target = this.nextIndex();
    if (target < 0 || target === this.lastPrefetchedIndex) return;
    this.lastPrefetchedIndex = target;

    const track = this.queue[target];
    this.resolver.prefetch(track.id, track.name, track.artistName, track.durationMs);
  }

  // ── Observable state ─────────────────────────────────────────────────────

  get state(): PlayerState { return this._state; }
  get positionMs(): number { return this._positionMs; }
  get durationMs(): number { return this._durationMs; }
  get bufferedMs(): number { return this._bufferedMs; }
  get repeat(): RepeatMode { return this._repeat; }
  get shuffle(): boolean { return this._shuffle; }
  get current(): PlaybackTrack | null { return this.index >= 0 ? this.queue[this.index] : null; }
  get currentIndex(): number { return this.index; }
  get currentQueue(): PlaybackTrack[] { return [...this.queue]; }

  getState(): PlayerState { return this._state; }
  getCurrentTrack(): PlaybackTrack | null { return this.current; }
  getPosition(): number { return this._positionMs; }
  getDuration(): number { return this._durationMs; }

  pause(): void {
    this.player?.pause().catch((err: BusinessError) => this.handleAvError(err));
  }

  resume(): void {
    if (this._state === PlayerState.PAUSED || this._state === PlayerState.COMPLETED) {
      this.player?.play().catch((err: BusinessError) => this.handleAvError(err));
    } else if (this._state === PlayerState.IDLE && this.index >= 0) {
      this.loadAt(this.index);
    }
  }

  onStateChange(cb: (state: PlayerState) => void): Unsubscribe {
    return this.subscribe(this.stateListeners, cb);
  }

  onPositionChange(cb: (positionMs: number) => void): Unsubscribe {
    return this.subscribe(this.positionListeners, cb);
  }

  onCurrentTrackChange(cb: (track: PlaybackTrack | null) => void): Unsubscribe {
    return this.subscribe(this.trackListeners, cb);
  }

  onError(cb: (message: string) => void): Unsubscribe {
    return this.subscribe(this.errorListeners, cb);
  }

  onQueueChange(cb: (queue: PlaybackTrack[], index: number) => void): Unsubscribe {
    this.queueListeners.push(cb);
    return () => {
      const at = this.queueListeners.indexOf(cb);
      if (at >= 0) this.queueListeners.splice(at, 1);
    };
  }

  private subscribe<T>(list: ((value: T) => void)[], cb: (value: T) => void): Unsubscribe {
    list.push(cb);
    return () => {
      const at = list.indexOf(cb);
      if (at >= 0) list.splice(at, 1);
    };
  }

  private setState(state: PlayerState): void {
    if (this._state === state) return;
    this._state = state;
    this.stateListeners.forEach(cb => cb(state));
  }

  private emitCurrentTrack(): void {
    const track = this.current;
    this.trackListeners.forEach(cb => cb(track));
  }

  private emitQueue(): void {
    const snapshot = this.currentQueue;
    const at = this.index;
    this.queueListeners.forEach(cb => cb(snapshot, at));
  }
}
