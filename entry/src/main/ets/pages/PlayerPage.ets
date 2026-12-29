/**
 * Full-screen now-playing view with scrubbing, transport, and the up-next list.
 */

import router from '@ohos.router';
import { PlaybackTrack } from '../models/PlaybackTrack';
import { PlayerService, PlayerState, RepeatMode } from '../services/PlayerService';
import { TrackDataSource } from '../models/TrackDataSource';
import { formatDuration } from '../utils/duration';

@Entry
@Component
struct PlayerPage {
  @State private track: PlaybackTrack | null = null;
  @State private state: PlayerState = PlayerState.IDLE;
  @State private positionMs: number = 0;
  @State private durationMs: number = 0;
  @State private scrubMs: number = -1;
  @State private queue: PlaybackTrack[] = [];
  @State private queueIndex: number = -1;
  @State private showQueue: boolean = false;
  @State private repeat: RepeatMode = RepeatMode.OFF;
  @State private shuffle: boolean = false;

  private trackSource: TrackDataSource = new TrackDataSource();
  private player = PlayerService.getInstance();
  private unsubs: (() => void)[] = [];

  aboutToAppear(): void {
    this.syncAll();

    this.unsubs.push(this.player.onCurrentTrackChange(t => {
      this.track = t;
      this.scrubMs = -1;
      this.positionMs = 0;
      // loadAt emits the track but not the queue, so re-read the index here or
      // the up-next highlight goes stale as songs advance on their own.
      this.queueIndex = this.player.currentIndex;
    }));
    this.unsubs.push(this.player.onStateChange(s => {
      this.state = s;
      if (s === PlayerState.PLAYING) this.durationMs = this.player.durationMs;
    }));
    this.unsubs.push(this.player.onPositionChange(p => {
      this.positionMs = p;
      this.durationMs = this.player.durationMs;
    }));
    this.unsubs.push(this.player.onQueueChange((q, i) => {
      this.queue = q;
      this.trackSource.reload(this.queue);
      this.queueIndex = i;
    }));
  }

  aboutToDisappear(): void {
    this.unsubs.forEach(u => u());
    this.unsubs = [];
  }

  private syncAll(): void {
    this.track = this.player.current;
    this.state = this.player.state;
    this.positionMs = this.player.positionMs;
    this.durationMs = this.player.durationMs;
    this.queue = this.player.currentQueue;
    this.trackSource.reload(this.queue);
    this.queueIndex = this.player.currentIndex;
    this.repeat = this.player.repeat;
    this.shuffle = this.player.shuffle;
  }

  private get displayedPosition(): number {
    return this.scrubMs >= 0 ? this.scrubMs : this.positionMs;
  }

  private get isPlaying(): boolean {
    return this.state === PlayerState.PLAYING;
  }

  private get busy(): boolean {
    return this.state === PlayerState.RESOLVING || this.state === PlayerState.BUFFERING;
  }

  build() {
    Column() {
      this.topBar()

      if (!this.track) {
        Column({ space: 12 }) {
          Text('Nothing playing')
            .fontSize(17)
            .fontColor($r('app.color.text_primary'))

          Text('Pick a track from Home, Search, or your Library.')
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
            .textAlign(TextAlign.Center)
            .padding({ left: 32, right: 32 })
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
      } else if (this.showQueue) {
        this.queueList()
      } else {
        this.nowPlaying()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.surface'))
  }

  @Builder
  private topBar() {
    Row() {
      Text('⌄')
        .fontSize(24)
        .fontColor($r('app.color.text_primary'))
        .width(44)
        .height(44)
        .textAlign(TextAlign.Center)
        .onClick(() => router.back())

      Blank()

      Text(this.showQueue ? 'Up next' : 'Now playing')
        .fontSize(12)
        .fontColor($r('app.color.text_secondary'))

      Blank()

      Text('☰')
        .fontSize(18)
        .fontColor(this.showQueue
          ? $r('app.color.spotube_green')
          : $r('app.color.text_primary'))
        .width(44)
        .height(44)
        .textAlign(TextAlign.Center)
        .onClick(() => {
          this.showQueue = !this.showQueue;
        })
    }
    .width('100%')
    .padding({ left: 8, right: 8, top: 8 })
  }

  @Builder
  private nowPlaying() {
    Column() {
      Column() {
        if (this.track!.imageUrl) {
          Image(this.track!.imageUrl)
            .width('78%')
            .aspectRatio(1)
            .borderRadius(10)
            .objectFit(ImageFit.Cover)
            .alt($r('app.media.ic_logo'))
        } else {
          Image($r('app.media.ic_logo'))
            .width('78%')
            .aspectRatio(1)
            .borderRadius(10)
            .objectFit(ImageFit.Contain)
            .backgroundColor($r('app.color.surface_elevated'))
        }
      }
      .width('100%')
      .padding({ top: 16, bottom: 28 })

      Column({ space: 6 }) {
        Text(this.track!.name)
          .fontSize(21)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .textAlign(TextAlign.Center)

        Text(this.track!.artistName)
          .fontSize(15)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .textAlign(TextAlign.Center)
      }
      .width('100%')
      .padding({ left: 28, right: 28 })

      this.seekRow()
      this.transportRow()

      Blank()
    }
    .layoutWeight(1)
    .width('100%')
  }

  @Builder
  private seekRow() {
    Column() {
      Slider({
        value: this.displayedPosition,
        min: 0,
        max: this.durationMs > 0 ? this.durationMs : 1,
        step: 1000,
        style: SliderStyle.OutSet,
      })
        .width('100%')
        .trackColor($r('app.color.divider'))
        .selectedColor($r('app.color.spotube_green'))
        .blockColor($r('app.color.spotube_green'))
        .onChange((value: number, mode: SliderChangeMode) => {
          this.scrubMs = value;
          // Only commit on release — seeking mid-drag stalls the stream.
          if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) {
            this.player.seekTo(value);
            this.scrubMs = -1;
          }
        })

      Row() {
        Text(formatDuration(this.displayedPosition))
          .fontSize(11)
          .fontColor($r('app.color.text_secondary'))

        Blank()

        Text(formatDuration(this.durationMs))
          .fontSize(11)
          .fontColor($r('app.color.text_secondary'))
      }
      .width('100%')
    }
    .width('100%')
    .padding({ left: 24, right: 24, top: 24 })
  }

  @Builder
  private transportRow() {
    Row() {
      Text('🔀')
        .fontSize(17)
        .fontColor(this.shuffle
          ? $r('app.color.spotube_green')
          : $r('app.color.text_secondary'))
        .width(48)
        .height(48)
        .textAlign(TextAlign.Center)
        .onClick(() => {
          this.shuffle = !this.shuffle;
          this.player.setShuffle(this.shuffle);
        })

      Text('⏮')
        .fontSize(26)
        .fontColor($r('app.color.text_primary'))
        .width(64)
        .height(64)
        .textAlign(TextAlign.Center)
        .onClick(() => this.player.previous())

      Stack() {
        Circle()
          .width(68)
          .height(68)
          .fill($r('app.color.spotube_green'))

        if (this.busy) {
          LoadingProgress()
            .width(30)
            .height(30)
            .color('#000000')
        } else {
          Text(this.isPlaying ? '❚❚' : '▶')
            .fontSize(this.isPlaying ? 18 : 24)
            .fontColor('#000000')
        }
      }
      .width(68)
      .height(68)
      .onClick(() => this.player.togglePlayPause())

      Text('⏭')
        .fontSize(26)
        .fontColor($r('app.color.text_primary'))
        .width(64)
        .height(64)
        .textAlign(TextAlign.Center)
        .onClick(() => this.player.next())

      Text(this.repeat === RepeatMode.ONE ? '🔂' : '🔁')
        .fontSize(17)
        .fontColor(this.repeat === RepeatMode.OFF
          ? $r('app.color.text_secondary')
          : $r('app.color.spotube_green'))
        .width(48)
        .height(48)
        .textAlign(TextAlign.Center)
        .onClick(() => {
          this.repeat = this.player.cycleRepeat();
        })
    }
    .width('100%')
    .justifyContent(FlexAlign.SpaceBetween)
    .padding({ left: 16, right: 16, top: 12 })
  }

  @Builder
  private queueList() {
    Column() {
      if (this.queue.length === 0) {
        Column({ space: 10 }) {
          Text('Queue is empty')
            .fontSize(15)
            .fontColor($r('app.color.text_primary'))

          Text('Play something and it will line up here.')
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
      } else {
        Text(`${this.queue.length} tracks`)
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .width('100%')
          .padding({ left: 20, top: 8, bottom: 8 })

        List() {
          LazyForEach(this.trackSource, (item: PlaybackTrack, index: number) => {
            ListItem() {
              Row({ space: 12 }) {
                Text(index === this.queueIndex ? '▶' : `${index + 1}`)
                  .fontSize(index === this.queueIndex ? 12 : 13)
                  .fontColor(index === this.queueIndex
                    ? $r('app.color.spotube_green')
                    : $r('app.color.text_secondary'))
                  .width(28)
                  .textAlign(TextAlign.Center)

                Column({ space: 3 }) {
                  Text(item.name)
                    .fontSize(14)
                    .fontColor(index === this.queueIndex
                      ? $r('app.color.spotube_green')
                      : $r('app.color.text_primary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })

                  Text(item.artistName)
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)

                Text(formatDuration(item.durationMs))
                  .fontSize(11)
                  .fontColor($r('app.color.text_secondary'))
              }
              .width('100%')
              .padding({ left: 12, right: 20, top: 10, bottom: 10 })
              .onClick(() => {
                this.player.playIndex(index);
                this.showQueue = false;
              })
            }
          }, (item: PlaybackTrack, index: number) => `q-${item.id}-${index}`)
        }
        .layoutWeight(1)
        .width('100%')
        .scrollBar(BarState.Auto)
        .divider({
          strokeWidth: 1,
          color: $r('app.color.divider'),
          startMargin: 40,
          endMargin: 20,
        })
      }
    }
    .layoutWeight(1)
    .width('100%')
  }
}
