/**
 * Artist detail: header, top tracks, albums, related artists.
 *
 * Sections load on-demand (albums/related are lazy). Tap album → AlbumPage.
 */

import router from '@ohos.router';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  SpotifyApiService,
  SpotifyArtist,
  SpotifyAlbumSimple,
  SpotifyTrack,
} from '../services/SpotifyApiService';
import { PlaybackTrack, toPlaybackTracks } from '../models/PlaybackTrack';
import { PlayerService } from '../services/PlayerService';
import { formatDuration } from '../utils/duration';

const TAG = 'ArtistPage';
const DOMAIN = 0x0000;

interface AlbumTile {
  id: string;
  name: string;
  year: string;
  imageUrl: string;
}

@Entry
@Component
struct ArtistPage {
  @State private artist: SpotifyArtist | null = null;
  @State private topTracks: PlaybackTrack[] = [];
  @State private albums: AlbumTile[] = [];
  @State private relatedArtists: SpotifyArtist[] = [];
  @State private loading: boolean = true;
  @State private errorMessage: string = '';
  @State private albumsLoaded: boolean = false;

  private api = SpotifyApiService.getInstance();
  private player = PlayerService.getInstance();
  private artistId: string = '';

  aboutToAppear(): void {
    const params = router.getParams() as Record<string, string>;
    if (!params || !params.artistId) {
      this.errorMessage = 'Missing artist ID';
      this.loading = false;
      return;
    }
    this.artistId = params.artistId;
    this.loadArtist();
  }

  private async loadArtist(): Promise<void> {
    this.loading = true;
    this.errorMessage = '';
    try {
      const artist = await this.api.getArtist(this.artistId);
      this.artist = artist;

      const topResult = await this.api.getArtistTopTracks(this.artistId);
      this.topTracks = toPlaybackTracks(topResult);
    } catch (err) {
      this.errorMessage = (err as Error).message;
      hilog.error(DOMAIN, TAG, 'load failed: %{public}s', this.errorMessage);
    } finally {
      this.loading = false;
    }
  }

  private async loadAlbums(): Promise<void> {
    if (this.albumsLoaded) return;
    try {
      const page = await this.api.getArtistAlbums(this.artistId, 20);
      const tiles: AlbumTile[] = [];
      for (const a of page.items) {
        const tile: AlbumTile = {
          id: a.id,
          name: a.name,
          year: a.release_date.split('-')[0],
          imageUrl: a.images.length > 0 ? a.images[0].url : '',
        };
        tiles.push(tile);
      }
      this.albums = tiles;
      this.albumsLoaded = true;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'albums load failed: %{public}s', (err as Error).message);
    }
  }

  private async loadRelated(): Promise<void> {
    try {
      const result = await this.api.getRelatedArtists(this.artistId);
      this.relatedArtists = result.slice(0, 6);
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'related artists failed: %{public}s', (err as Error).message);
    }
  }

  build() {
    Stack() {
      if (this.loading) {
        this.loadingView()
      } else if (this.errorMessage) {
        this.errorView()
      } else if (this.artist) {
        this.artistContent()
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
      Text('Failed to load artist')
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
        .onClick(() => this.loadArtist())
        .margin({ top: 8 })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  private artistContent() {
    Scroll() {
      Column() {
        this.headerSection()
        this.topTracksSection()
        this.albumsSection()
        this.relatedSection()
      }
      .width('100%')
      .padding({ bottom: 80 })
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Auto)
    .onReachEnd(() => {
      if (!this.albumsLoaded) {
        this.loadAlbums();
        this.loadRelated();
      }
    })
  }

  @Builder
  private headerSection() {
    Column({ space: 12 }) {
      // Artist image
      if (this.artist!.images.length > 0) {
        Image(this.artist!.images[0].url)
          .width(160)
          .height(160)
          .borderRadius(80)
          .objectFit(ImageFit.Cover)
      } else {
        Column() {
          Text(this.artist!.name.charAt(0))
            .fontSize(48)
            .fontColor($r('app.color.text_primary'))
        }
        .width(160)
        .height(160)
        .borderRadius(80)
        .backgroundColor($r('app.color.surface_elevated'))
        .justifyContent(FlexAlign.Center)
      }

      // Name
      Text(this.artist!.name)
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .textAlign(TextAlign.Center)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })

      // Followers
      Text(`${(this.artist!.followers?.total ?? 0).toLocaleString()} followers`)
        .fontSize(13)
        .fontColor($r('app.color.text_secondary'))

      // Play top tracks
      Button('Play top tracks')
        .fontSize(14)
        .fontColor(Color.White)
        .backgroundColor($r('app.color.spotube_green'))
        .width(160)
        .height(40)
        .borderRadius(20)
        .onClick(() => {
          if (this.topTracks.length > 0) {
            this.player.playQueue(this.topTracks, 0);
            router.pushUrl({ url: 'pages/PlayerPage' });
          }
        })
        .margin({ top: 4 })
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 24, bottom: 20 })
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  private topTracksSection() {
    if (this.topTracks.length > 0) {
      Column({ space: 8 }) {
        Text('Popular')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .width('100%')
          .padding({ left: 16, top: 12, bottom: 4 })

        ForEach(this.topTracks.slice(0, 5), (track: PlaybackTrack, index: number) => {
          Row() {
            Text(`${index + 1}`)
              .fontSize(13)
              .fontColor($r('app.color.text_secondary'))
              .width(32)
              .textAlign(TextAlign.Center)

            Column({ space: 2 }) {
              Text(track.name)
                .fontSize(14)
                .fontColor($r('app.color.text_primary'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')

              Text(`${track.artistName} • ${formatDuration(track.durationMs)}`)
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
          .padding({ left: 12, right: 12, top: 8, bottom: 8 })
          .onClick(() => {
            this.player.playQueue(this.topTracks, index);
            router.pushUrl({ url: 'pages/PlayerPage' });
          })
        }, (track: PlaybackTrack, index: number) => `top-${track.id}-${index}`)
      }
      .width('100%')
    }
  }

  @Builder
  private albumsSection() {
    if (this.albums.length > 0) {
      Column({ space: 8 }) {
        Text('Albums')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .width('100%')
          .padding({ left: 16, top: 16, bottom: 4 })

        Scroll() {
          Row({ space: 12 }) {
            ForEach(this.albums, (album: AlbumTile) => {
              Column({ space: 6 }) {
                Stack() {
                  if (album.imageUrl) {
                    Image(album.imageUrl)
                      .width(120)
                      .height(120)
                      .borderRadius(4)
                      .objectFit(ImageFit.Cover)
                  } else {
                    Column() {
                      Text('♫')
                        .fontSize(24)
                        .fontColor($r('app.color.text_secondary'))
                    }
                    .width(120)
                    .height(120)
                    .borderRadius(4)
                    .backgroundColor($r('app.color.surface_elevated'))
                    .justifyContent(FlexAlign.Center)
                  }
                }

                Text(album.name)
                  .fontSize(12)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width(120)

                Text(album.year)
                  .fontSize(11)
                  .fontColor($r('app.color.text_secondary'))
              }
              .onClick(() => {
                router.pushUrl({
                  url: 'pages/AlbumPage',
                  params: { albumId: album.id }
                });
              })
            }, (album: AlbumTile) => `album-${album.id}`)
          }
          .padding({ left: 16, right: 16 })
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%')
      }
      .width('100%')
    }
  }

  @Builder
  private relatedSection() {
    if (this.relatedArtists.length > 0) {
      Column({ space: 8 }) {
        Text('Fans also like')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .width('100%')
          .padding({ left: 16, top: 16, bottom: 4 })

        Scroll() {
          Row({ space: 16 }) {
            ForEach(this.relatedArtists, (related: SpotifyArtist) => {
              Column({ space: 6 }) {
                Stack() {
                  if (related.images.length > 0) {
                    Image(related.images[0].url)
                      .width(96)
                      .height(96)
                      .borderRadius(48)
                      .objectFit(ImageFit.Cover)
                  } else {
                    Column() {
                      Text(related.name.charAt(0))
                        .fontSize(24)
                        .fontColor($r('app.color.text_primary'))
                    }
                    .width(96)
                    .height(96)
                    .borderRadius(48)
                    .backgroundColor($r('app.color.surface_elevated'))
                    .justifyContent(FlexAlign.Center)
                  }
                }

                Text(related.name)
                  .fontSize(12)
                  .fontColor($r('app.color.text_primary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width(96)
                  .textAlign(TextAlign.Center)
              }
              .onClick(() => {
                router.pushUrl({
                  url: 'pages/ArtistPage',
                  params: { artistId: related.id }
                });
              })
            }, (related: SpotifyArtist) => `related-${related.id}`)
          }
          .padding({ left: 16, right: 16 })
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%')
      }
      .width('100%')
    }
  }
}
