/**
 * Audio playback service wrapping HarmonyOS AVPlayer.
 * Singleton — one player instance for the whole app.
 */

import media from '@ohos.multimedia.media';

export enum PlayerState {
  IDLE = 'IDLE',
  LOADING = 'LOADING',
  PLAYING = 'PLAYING',
  PAUSED = 'PAUSED',
  ERROR = 'ERROR',
}

export class PlayerService {
  private static instance: PlayerService;
  private player: media.AVPlayer | null = null;
  private _state: PlayerState = PlayerState.IDLE;
  private _positionMs: number = 0;
  private _durationMs: number = 0;
  private stateListeners: ((state: PlayerState) => void)[] = [];
  private positionListeners: ((pos: number) => void)[] = [];

  static getInstance(): PlayerService {
    if (!PlayerService.instance) {
      PlayerService.instance = new PlayerService();
    }
    return PlayerService.instance;
  }

  async init(): Promise<void> {
    this.player = await media.createAVPlayer();
    this.bindEvents();
  }

  private bindEvents(): void {
    if (!this.player) return;

    this.player.on('stateChange', (state: string) => {
      switch (state) {
        case 'playing': this.setState(PlayerState.PLAYING); break;
        case 'paused': this.setState(PlayerState.PAUSED); break;
        case 'idle': this.setState(PlayerState.IDLE); break;
        case 'error': this.setState(PlayerState.ERROR); break;
      }
    });

    this.player.on('timeUpdate', (time: number) => {
      this._positionMs = time;
      this.positionListeners.forEach(cb => cb(time));
    });

    this.player.on('durationUpdate', (duration: number) => {
      this._durationMs = duration;
    });
  }

  async play(url: string): Promise<void> {
    if (!this.player) await this.init();
    this.setState(PlayerState.LOADING);
    this.player!.url = url;
    await this.player!.prepare();
    await this.player!.play();
  }

  async pause(): Promise<void> {
    await this.player?.pause();
  }

  async resume(): Promise<void> {
    await this.player?.play();
  }

  async seekTo(positionMs: number): Promise<void> {
    await this.player?.seek(positionMs);
  }

  async stop(): Promise<void> {
    await this.player?.stop();
    await this.player?.reset();
  }

  get state(): PlayerState { return this._state; }
  get positionMs(): number { return this._positionMs; }
  get durationMs(): number { return this._durationMs; }

  onStateChange(cb: (state: PlayerState) => void): void {
    this.stateListeners.push(cb);
  }

  onPositionChange(cb: (pos: number) => void): void {
    this.positionListeners.push(cb);
  }

  private setState(state: PlayerState): void {
    this._state = state;
    this.stateListeners.forEach(cb => cb(state));
  }
}
