/**
 * Mini player bar — persistent bottom bar showing current track with play/pause.
 *
 * Shown on all pages except PlayerPage and LoginPage. Tapping opens the full
 * player, play/pause button controls playback without navigation.
 */

import { hilog } from '@kit.PerformanceAnalysisKit';
import { PlayerService, PlayerState } from '../services/PlayerService';
import { PlaybackTrack } from '../models/PlaybackTrack';

const TAG = 'MiniPlayerBar';
const DOMAIN = 0x0000;

@Component
export struct MiniPlayerBar {
  @State private currentTrack: PlaybackTrack | null = null;
  @State private isPlaying: boolean = false;
  @State private progress: number = 0;

  private player = PlayerService.getInstance();
  private unsubs: (() => void)[] = [];
  private progressTimer: number = -1;

  onTap: () => void = () => {};

  aboutToAppear(): void {
    this.unsubs.push(this.player.onCurrentTrackChange(t => {
      this.currentTrack = t;
      this.startProgressTracking();
    }));
    this.unsubs.push(this.player.onStateChange(s => {
      this.isPlaying = s === PlayerState.PLAYING;
    }));
    this.currentTrack = this.player.getCurrentTrack();
    this.isPlaying = this.player.getState() === PlayerState.PLAYING;
  }

  aboutToDisappear(): void {
    this.unsubs.forEach(u => u());
    this.unsubs = [];
    this.stopProgressTracking();
  }

  private startProgressTracking(): void {
    this.stopProgressTracking();
    if (!this.currentTrack) return;

    this.progressTimer = setInterval(() => {
      const pos = this.player.getPosition();
      const dur = this.player.getDuration();
      this.progress = dur > 0 ? (pos / dur) * 100 : 0;
    }, 1000);
  }

  private stopProgressTracking(): void {
    if (this.progressTimer >= 0) {
      clearInterval(this.progressTimer);
      this.progressTimer = -1;
    }
  }

  private togglePlay(): void {
    if (this.isPlaying) {
      this.player.pause();
    } else {
      this.player.resume();
    }
  }

  build() {
    if (this.currentTrack) {
      Column() {
        Row()
          .width(`${this.progress}%`)
          .height(2)
          .backgroundColor($r('app.color.spotube_green'))

        Row({ space: 12 }) {
          if (this.currentTrack.coverUrl) {
            Image(this.currentTrack.coverUrl)
              .width(48)
              .height(48)
              .borderRadius(4)
              .objectFit(ImageFit.Cover)
              .alt($r('app.media.ic_logo'))
          } else {
            Column()
              .width(48)
              .height(48)
              .borderRadius(4)
              .backgroundColor($r('app.color.surface_card'))
          }

          Column({ space: 2 }) {
            Text(this.currentTrack.title)
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })

            Text(this.currentTrack.artist)
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Text(this.isPlaying ? '⏸' : '▶')
            .fontSize(20)
            .fontColor($r('app.color.text_primary'))
            .width(40)
            .height(40)
            .textAlign(TextAlign.Center)
            .onClick(() => this.togglePlay())
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 8, bottom: 8 })
        .onClick(() => this.onTap())
      }
      .width('100%')
      .backgroundColor($r('app.color.surface_elevated'))
      .borderRadius({ topLeft: 8, topRight: 8 })
    }
  }
}
