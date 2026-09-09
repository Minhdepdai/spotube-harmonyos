import router from '@ohos.router';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { PlayerService, PlayerState } from '../services/PlayerService';
import { PlaybackTrack } from '../models/PlaybackTrack';

const TAG = 'QueuePage';
const DOMAIN = 0x0000;

@Entry
@Component
struct QueuePage {
  @State private queue: PlaybackTrack[] = [];
  @State private currentIndex: number = 0;
  @State private currentTrack: PlaybackTrack | null = null;
  @State private isPlaying: boolean = false;

  private player = PlayerService.getInstance();
  private unsubs: (() => void)[] = [];

  aboutToAppear(): void {
    this.unsubs.push(this.player.onQueueChange((tracks, index) => {
      hilog.debug(DOMAIN, TAG, 'queue changed: %{public}d tracks at index %{public}d', tracks.length, index);
      this.queue = tracks;
      this.currentIndex = index;
    }));
    this.unsubs.push(this.player.onCurrentTrackChange(t => {
      this.currentTrack = t;
    }));
    this.unsubs.push(this.player.onStateChange(s => {
      this.isPlaying = s === PlayerState.PLAYING;
    }));
    this.queue = this.player.getCurrentQueue();
    this.currentIndex = this.player.currentIndex;
    this.currentTrack = this.player.current;
  }

  aboutToDisappear(): void {
    this.unsubs.forEach(u => u());
  }

  private playAt(index: number): void {
    hilog.info(DOMAIN, TAG, 'play at index %{public}d', index);
    this.player.playQueue(this.queue, index);
  }

  private removeFromQueue(index: number): void {
    if (index === this.currentIndex) {
      return;
    }
    hilog.info(DOMAIN, TAG, 'remove from queue at %{public}d', index);
    const newQueue = [...this.queue];
    newQueue.splice(index, 1);
    const newIndex = index < this.currentIndex ? this.currentIndex - 1 : this.currentIndex;
    this.player.setQueue(newQueue, newIndex);
  }

  private clearQueue(): void {
    hilog.info(DOMAIN, TAG, 'clear queue');
    this.player.setQueue([], -1);
    router.back();
  }

  build() {
    Column() {
      Row() {
        Text('←')
          .fontSize(24)
          .fontColor($r('app.color.text_primary'))
          .width(40)
          .height(40)
          .textAlign(TextAlign.Center)
          .onClick(() => router.back())

        Text('Queue')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .layoutWeight(1)

        if (this.queue.length > 0) {
          Text('Clear')
            .fontSize(14)
            .fontColor($r('app.color.spotube_green'))
            .onClick(() => this.clearQueue())
        }
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 16, bottom: 12 })

      if (this.queue.length === 0) {
        Column() {
          Text('🎵')
            .fontSize(48)
            .margin({ bottom: 16 })

          Text('Queue is empty')
            .fontSize(18)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary'))
            .margin({ bottom: 8 })

          Text('Play something to start your queue')
            .fontSize(14)
            .fontColor($r('app.color.text_secondary'))
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: 2 }) {
          ForEach(this.queue, (track: PlaybackTrack, index: number) => {
            ListItem() {
              Row({ space: 12 }) {
                if (track.coverUrl) {
                  Image(track.coverUrl)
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
                  Text(track.title)
                    .fontSize(14)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(index === this.currentIndex ? $r('app.color.spotube_green') : $r('app.color.text_primary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })

                  Text(track.artist)
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary'))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)

                if (index !== this.currentIndex) {
                  Text('✕')
                    .fontSize(16)
                    .fontColor($r('app.color.text_secondary'))
                    .width(32)
                    .height(32)
                    .textAlign(TextAlign.Center)
                    .onClick(() => this.removeFromQueue(index))
                }
              }
              .width('100%')
              .padding({ left: 16, right: 16, top: 8, bottom: 8 })
              .backgroundColor(index === this.currentIndex ? $r('app.color.surface_card') : Color.Transparent)
              .onClick(() => this.playAt(index))
            }
          }, (track: PlaybackTrack, index: number) => `queue-${track.id}-${index}`)
        }
        .layoutWeight(1)
        .width('100%')
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.surface'))
  }
}
