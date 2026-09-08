/**
 * Mini transport pinned above the tab bar. Hidden until something is queued.
 *
 * Subscribes to PlayerService directly and mirrors the values it needs into
 * local @State — that keeps the bar reactive without a global store, and the
 * unsubscribe list prevents listeners leaking across page navigations.
 */

import router from '@ohos.router';
import { PlaybackTrack } from '../models/PlaybackTrack';
import { PlayerService, PlayerState } from '../services/PlayerService';

@Component
export struct PlayerBar {
  @State private track: PlaybackTrack | null = null;
  @State private state: PlayerState = PlayerState.IDLE;
  @State private positionMs: number = 0;
  @State private durationMs: number = 0;
  private player = PlayerService.getInstance();
  private unsubs: (() => void)[] = [];

  aboutToAppear(): void {
    this.track = this.player.current;
    this.state = this.player.state;
    this.positionMs = this.player.positionMs;
    this.durationMs = this.player.durationMs;

    this.unsubs.push(this.player.onCurrentTrackChange(t => { this.track = t; }));
    this.unsubs.push(this.player.onStateChange(s => { this.state = s; }));
    this.unsubs.push(this.player.onPositionChange(p => {
      this.positionMs = p;
      this.durationMs = this.player.durationMs;
    }));
  }

  aboutToDisappear(): void {
    this.unsubs.forEach(u => u());
    this.unsubs = [];
  }

  private get progress(): number {
    if (this.durationMs <= 0) return 0;
    return Math.min(100, (this.positionMs / this.durationMs) * 100);
  }

  private get isPlaying(): boolean {
    return this.state === PlayerState.PLAYING;
  }

  private get busy(): boolean {
    return this.state === PlayerState.RESOLVING || this.state === PlayerState.BUFFERING;
  }

  build() {
    if (this.track) {
      Column() {
        // Hairline progress — cheaper to re-render than a Slider at 10 Hz.
        Stack({ alignContent: Alignment.Start }) {
          Row()
            .width('100%')
            .height(2)
            .backgroundColor($r('app.color.divider'))

          Row()
            .width(`${this.progress}%`)
            .height(2)
            .backgroundColor($r('app.color.spotube_green'))
        }
        .width('100%')
        .height(2)

        Row({ space: 12 }) {
          if (this.track!.imageUrl) {
            Image(this.track!.imageUrl)
              .width(42)
              .height(42)
              .borderRadius(4)
              .objectFit(ImageFit.Cover)
              .alt($r('app.media.ic_logo'))
          } else {
            Column()
              .width(42)
              .height(42)
              .borderRadius(4)
              .backgroundColor($r('app.color.surface_card'))
          }

          Column({ space: 3 }) {
            Text(this.track!.name)
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })

            Text(this.state === PlayerState.ERROR
              ? 'Playback failed — tap to retry'
              : this.track!.artistName)
              .fontSize(12)
              .fontColor(this.state === PlayerState.ERROR
                ? '#E57373'
                : $r('app.color.text_secondary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
          .onClick(() => router.pushUrl({ url: 'pages/PlayerPage' }))

          if (this.busy) {
            LoadingProgress()
              .width(22)
              .height(22)
              .color($r('app.color.spotube_green'))
          } else {
            Text(this.isPlaying ? '❚❚' : '▶')
              .fontSize(this.isPlaying ? 13 : 17)
              .fontColor($r('app.color.text_primary'))
              .width(40)
              .height(40)
              .textAlign(TextAlign.Center)
              .onClick(() => this.player.togglePlayPause())
          }

          Text('⏭')
            .fontSize(16)
            .fontColor($r('app.color.text_primary'))
            .width(36)
            .height(40)
            .textAlign(TextAlign.Center)
            .onClick(() => this.player.next())
        }
        .width('100%')
        .padding({ left: 12, right: 8, top: 8, bottom: 8 })
      }
      .width('100%')
      .backgroundColor($r('app.color.surface_elevated'))
    }
  }
}
