/**
 * One row in a track list. Tapping it plays the track within its parent queue.
 */

import { PlaybackTrack } from '../models/PlaybackTrack';
import { formatDuration } from '../utils/duration';

@Component
export struct TrackCard {
  @Prop track: PlaybackTrack;
  @Prop index: number = 0;
  @Prop isCurrent: boolean = false;
  @Prop isPlaying: boolean = false;
  @Prop showArt: boolean = true;
  @Prop showLike: boolean = false;
  @Prop liked: boolean = false;
  /** Parent supplies the queue context — the card itself does not own playback. */
  onPlay: (track: PlaybackTrack, index: number) => void = () => {};
  onToggleLike: (track: PlaybackTrack, liked: boolean) => void = () => {};

  build() {
    Row({ space: 12 }) {
      if (this.showArt) {
        this.leading()
      }

      Column({ space: 4 }) {
        Row({ space: 6 }) {
          Text(this.track.name)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.isCurrent ? $r('app.color.spotube_green') : $r('app.color.text_primary'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)

          if (this.track.explicit) {
            Text('E')
              .fontSize(9)
              .fontColor($r('app.color.text_secondary'))
              .padding({ left: 4, right: 4, top: 1, bottom: 1 })
              .borderRadius(2)
              .border({ width: 1, color: $r('app.color.text_secondary') })
          }
        }
        .width('100%')

        Text(this.track.artistName)
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      Text(formatDuration(this.track.durationMs))
        .fontSize(12)
        .fontColor($r('app.color.text_secondary'))

      if (this.showLike) {
        Text(this.liked ? '♥' : '♡')
          .fontSize(16)
          .fontColor(this.liked ? $r('app.color.spotube_green') : $r('app.color.text_secondary'))
          .width(32)
          .height(32)
          .textAlign(TextAlign.Center)
          .onClick(() => this.onToggleLike(this.track, !this.liked))
      }
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 10, bottom: 10 })
    .backgroundColor(this.isCurrent ? $r('app.color.surface_card') : Color.Transparent)
    .onClick(() => this.onPlay(this.track, this.index))
  }

  @Builder
  private leading() {
    Stack() {
      if (this.track.imageUrl) {
        Image(this.track.imageUrl)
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

      // The current track swaps its art for transport state.
      if (this.isCurrent) {
        Column()
          .width(48)
          .height(48)
          .borderRadius(4)
          .backgroundColor('#99000000')

        if (this.isPlaying) {
          this.pauseGlyph()
        } else {
          this.playGlyph()
        }
      }
    }
    .width(48)
    .height(48)
  }

  @Builder
  private playGlyph() {
    Text('▶')
      .fontSize(16)
      .fontColor('#FFFFFF')
      .width(48)
      .height(48)
      .textAlign(TextAlign.Center)
  }

  @Builder
  private pauseGlyph() {
    Text('❚❚')
      .fontSize(12)
      .fontColor($r('app.color.spotube_green'))
      .width(48)
      .height(48)
      .textAlign(TextAlign.Center)
  }
}
