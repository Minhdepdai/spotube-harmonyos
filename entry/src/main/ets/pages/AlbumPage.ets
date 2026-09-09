/**
 * Album detail: cover, metadata, full track list with playback.
 *
 * Loads album once, caches in @State. Track list uses LazyForEach for large albums.
 */

import router from '@ohos.router';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { SpotifyApiService, SpotifyAlbumSimple, SpotifyTrack } from '../services/SpotifyApiService';
import { PlaybackTrack, toPlaybackTracks } from '../models/PlaybackTrack';
import { PlayerService } from '../services/PlayerService';
import { TrackCard } from '../components/TrackCard';
import { formatDuration } from '../utils/duration';

const TAG = 'AlbumPage';
const DOMAIN = 0x0000;

@Entry
@Component
struct AlbumPage {
  @State private album: SpotifyAlbumSimple | null = null;
  @State private tracks: PlaybackTrack[] = [];
  @State private loading: boolean = true;
  @State private errorMessage: string = '';

  private api = SpotifyApiService.getInstance();
  private player = PlayerService.getInstance();
  private albumId: string = '';

  aboutToAppear(): void {
    const params = router.getParams() as Record<string, string>;
    if (!params || !params.albumId) {
      this.errorMessage = 'Missing album ID';
      this.loading = false;
      return;
    }
    this.albumId = params.albumId;
    this.loadAlbum();
  }

  private async loadAlbum(): Promise<void> {
    this.loading = true;
    this.errorMessage = '';
    try {
      const data = await this.api.getAlbum(this.albumId);
      this.album = data;
      this.tracks = toPlaybackTracks(data.tracks.items);
    } catch (err) {
      this.errorMessage = (err as Error).message;
      hilog.error(DOMAIN, TAG, 'load failed: %{public}s', this.errorMessage);
    } finally {
      this.loading = false;
    }
  }

  build() {
    Stack() {
      if (this.loading) {
        this.loadingView()
      } else if (this.errorMessage) {
        this.errorView()
      } else if (this.album) {
        this.albumContent()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.surface'))
  }

  @Builder
  private loadingView() {
    Column() {
      LoadingProgress()
        .width(40)
        .height(40)
        .color($r('app.color.spotube_green'))
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  private errorView() {
    Column({ space: 12 }) {
      Text('Failed to load album')
        .fontSize(16)
        .fontColor($r('app.color.text_primary'))

      Text(this.errorMessage)
        .fontSize(13)
        .fontColor($r('app.color.text_secondary'))
        .textAlign(TextAlign.Center)
        .padding({ left: 20, right: 20 })

      Button('Retry')
        .fontSize(14)
        .fontColor(Color.White)
        .backgroundColor($r('app.color.spotube_green'))
        .onClick(() => this.loadAlbum())
        .margin({ top: 8 })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  private albumContent() {
    Scroll() {
      Column() {
        // Header with cover + metadata
        this.headerSection()

        // Track list
        List({ space: 0 }) {
          ForEach(this.tracks, (track: PlaybackTrack, index: number) => {
            ListItem() {
              this.trackRow(track, index)
            }
          }, (track: PlaybackTrack, index: number) => `${track.id}-${index}`)
        }
        .width('100%')
      }
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Auto)
  }

  @Builder
  private headerSection() {
    Column({ space: 12 }) {
      // Album cover
      if (this.album!.images.length > 0) {
        Image(this.album!.images[0].url)
          .width(200)
          .height(200)
          .borderRadius(4)
          .objectFit(ImageFit.Cover)
      } else {
        Column() {
          Text('♫')
            .fontSize(48)
            .fontColor($r('app.color.text_secondary'))
        }
        .width(200)
        .height(200)
        .borderRadius(4)
        .backgroundColor($r('app.color.surface_elevated'))
        .justifyContent(FlexAlign.Center)
      }

      // Album name
      Text(this.album!.name)
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .textAlign(TextAlign.Center)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')

      // Artist
      Text(this.album!.artists.map(a => a.name).join(', '))
        .fontSize(14)
        .fontColor($r('app.color.text_secondary'))
        .textAlign(TextAlign.Center)

      // Year + track count
      Text(`${this.album!.release_date.split('-')[0]} • ${this.tracks.length} tracks`)
        .fontSize(12)
        .fontColor($r('app.color.text_secondary'))

      // Play button
      Button('Play album')
        .fontSize(14)
        .fontColor(Color.White)
        .backgroundColor($r('app.color.spotube_green'))
        .width(140)
        .height(40)
        .borderRadius(20)
        .onClick(() => {
          if (this.tracks.length > 0) {
            this.player.playQueue(this.tracks, 0);
            router.pushUrl({ url: 'pages/PlayerPage' });
          }
        })
        .margin({ top: 8 })
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 20, bottom: 20 })
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  private trackRow(track: PlaybackTrack, index: number) {
    Row() {
      // Track number
      Text(`${index + 1}`)
        .fontSize(13)
        .fontColor($r('app.color.text_secondary'))
        .width(36)
        .textAlign(TextAlign.Center)

      // Track info
      Column({ space: 2 }) {
        Text(track.name)
          .fontSize(14)
          .fontColor($r('app.color.text_primary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')

        Text(track.artistName)
          .fontSize(12)
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      // Duration
      Text(formatDuration(track.durationMs))
        .fontSize(12)
        .fontColor($r('app.color.text_secondary'))

      // Explicit badge
      if (track.explicit) {
        Text('E')
          .fontSize(10)
          .fontColor($r('app.color.text_secondary'))
          .backgroundColor($r('app.color.surface_elevated'))
          .borderRadius(2)
          .width(14)
          .height(14)
          .textAlign(TextAlign.Center)
          .margin({ left: 4 })
      }
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 10, bottom: 10 })
    .onClick(() => {
      this.player.playQueue(this.tracks, index);
      router.pushUrl({ url: 'pages/PlayerPage' });
    })
  }
}
