/**
 * Playlist detail: cover, description, full track list with pagination.
 *
 * Loads initial page, fetches more on scroll. Tap track → play from that index.
 */

import router from '@ohos.router';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  SpotifyApiService,
  SpotifyPlaylist,
  SpotifyTrack,
} from '../services/SpotifyApiService';
import { PlaybackTrack, unwrapTracks } from '../models/PlaybackTrack';
import { PlayerService } from '../services/PlayerService';
import { TrackDataSource } from '../models/TrackDataSource';
import { formatDuration } from '../utils/duration';

const TAG = 'PlaylistPage';
const DOMAIN = 0x0000;
const PAGE_SIZE = 50;

@Entry
@Component
struct PlaylistPage {
  @State private playlist: SpotifyPlaylist | null = null;
  @State private tracks: PlaybackTrack[] = [];
  @State private loading: boolean = true;
  @State private loadingMore: boolean = false;
  @State private errorMessage: string = '';
  @State private hasMore: boolean = false;
  @State private loadOffset: number = 0;

  private api = SpotifyApiService.getInstance();
  private trackSource: TrackDataSource = new TrackDataSource();
  private player = PlayerService.getInstance();
  private playlistId: string = '';

  aboutToAppear(): void {
    const params = router.getParams() as Record<string, string>;
    if (!params || !params.playlistId) {
      this.errorMessage = 'Missing playlist ID';
      this.loading = false;
      return;
    }
    this.playlistId = params.playlistId;
    this.loadPlaylist();
  }

  private async loadPlaylist(): Promise<void> {
    this.loading = true;
    this.errorMessage = '';
    try {
      const data = await this.api.getPlaylist(this.playlistId);
      this.playlist = data;
      this.tracks = unwrapTracks(data.tracks.items);
      this.trackSource.reload(this.tracks);
      this.loadOffset = this.tracks.length;
      this.hasMore = data.tracks.next !== null;
    } catch (err) {
      this.errorMessage = (err as Error).message;
      hilog.error(DOMAIN, TAG, 'load failed: %{public}s', this.errorMessage);
    } finally {
      this.loading = false;
    }
  }

  private async loadMore(): Promise<void> {
    if (!this.hasMore || this.loadingMore) return;
    this.loadingMore = true;
    try {
      const page = await this.api.getPlaylistTracks(this.playlistId, PAGE_SIZE, this.loadOffset);
      const moreTracks = unwrapTracks(page.items);
      this.tracks = [...this.tracks, ...moreTracks];
      this.trackSource.reload(this.tracks);
      this.loadOffset += moreTracks.length;
      this.hasMore = page.next !== null;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'load more failed: %{public}s', (err as Error).message);
    } finally {
      this.loadingMore = false;
    }
  }

  build() {
    Stack() {
      if (this.loading) {
        this.loadingView()
      } else if (this.errorMessage) {
        this.errorView()
      } else if (this.playlist) {
        this.playlistContent()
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
      Text('Failed to load playlist')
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
        .onClick(() => this.loadPlaylist())
        .margin({ top: 8 })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  private playlistContent() {
    List() {
      // Header
      ListItem() {
        this.headerSection()
      }

      // Tracks
      LazyForEach(this.trackSource, (track: PlaybackTrack, index: number) => {
        ListItem() {
          this.trackRow(track, index)
        }
      }, (track: PlaybackTrack, index: number) => `${track.id}-${index}`)

      // Loading more indicator
      if (this.loadingMore) {
        ListItem() {
          Row() {
            LoadingProgress()
              .width(24)
              .height(24)
              .color($r('app.color.spotube_green'))
          }
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .padding({ top: 12, bottom: 12 })
        }
      }
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Auto)
    .onReachEnd(() => {
      if (this.hasMore) this.loadMore();
    })
  }

  @Builder
  private headerSection() {
    Column({ space: 12 }) {
      // Playlist cover
      if (this.playlist!.images.length > 0) {
        Image(this.playlist!.images[0].url)
          .width(180)
          .height(180)
          .borderRadius(4)
          .objectFit(ImageFit.Cover)
          .shadow({ radius: 8, color: '#40000000', offsetX: 0, offsetY: 4 })
      } else {
        Column() {
          Text('♫')
            .fontSize(48)
            .fontColor($r('app.color.text_secondary'))
        }
        .width(180)
        .height(180)
        .borderRadius(4)
        .backgroundColor($r('app.color.surface_elevated'))
        .justifyContent(FlexAlign.Center)
      }

      // Playlist name
      Text(this.playlist!.name)
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .textAlign(TextAlign.Center)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')

      // Owner + track count
      Text(`${this.playlist!.owner.display_name} • ${this.tracks.length} tracks`)
        .fontSize(12)
        .fontColor($r('app.color.text_secondary'))

      // Description
      if (this.playlist!.description) {
        Text(this.playlist!.description)
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
          .textAlign(TextAlign.Center)
          .maxLines(3)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .padding({ left: 20, right: 20 })
      }

      // Play button
      Button('Play playlist')
        .fontSize(14)
        .fontColor(Color.White)
        .backgroundColor($r('app.color.spotube_green'))
        .width(160)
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
      // Track thumbnail
      if (track.imageUrl) {
        Image(track.imageUrl)
          .width(40)
          .height(40)
          .borderRadius(4)
          .objectFit(ImageFit.Cover)
      } else {
        Column() {
          Text('♫')
            .fontSize(16)
            .fontColor($r('app.color.text_secondary'))
        }
        .width(40)
        .height(40)
        .borderRadius(4)
        .backgroundColor($r('app.color.surface_elevated'))
        .justifyContent(FlexAlign.Center)
      }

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
      .padding({ left: 12 })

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
    .padding({ left: 12, right: 12, top: 8, bottom: 8 })
    .onClick(() => {
      this.player.playQueue(this.tracks, index);
      router.pushUrl({ url: 'pages/PlayerPage' });
    })
  }
}
