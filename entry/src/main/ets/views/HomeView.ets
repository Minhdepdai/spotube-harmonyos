/**
 * Home tab: a personalised landing surface built from the user's Spotify data.
 *
 * Each section loads independently — a failure in one (new releases is a common
 * casualty of a fresh account) leaves the rest of the page usable.
 */

import router from '@ohos.router';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { PlaybackTrack, toPlaybackTracks, unwrapTracks } from '../models/PlaybackTrack';
import { SpotifyApiService } from '../services/SpotifyApiService';
import { SpotifyAuthService } from '../services/SpotifyAuthService';
import { PlayerService, PlayerState } from '../services/PlayerService';
import { TrackCard } from '../components/TrackCard';
import { AlbumCard } from '../components/AlbumCard';
import { EmptyState } from '../components/EmptyState';

const TAG = 'HomeView';
const DOMAIN = 0x0000;

interface AlbumTile {
  id: string;
  name: string;
  artistName: string;
  imageUrl: string;
  releaseYear: string;
}

@Component
export struct HomeView {
  @State private displayName: string = '';
  @State private topTracks: PlaybackTrack[] = [];
  @State private recentTracks: PlaybackTrack[] = [];
  @State private newReleases: AlbumTile[] = [];
  @State private loading: boolean = true;
  @State private refreshing: boolean = false;
  @State private loadError: string = '';
  @State private currentTrackId: string = '';
  @State private isPlaying: boolean = false;

  private api = SpotifyApiService.getInstance();
  private auth = SpotifyAuthService.getInstance();
  private player = PlayerService.getInstance();
  private unsubs: (() => void)[] = [];

  aboutToAppear(): void {
    this.unsubs.push(this.player.onCurrentTrackChange(t => {
      this.currentTrackId = t?.id ?? '';
    }));
    this.unsubs.push(this.player.onStateChange(s => {
      this.isPlaying = s === PlayerState.PLAYING;
    }));
    this.loadAll();
  }

  aboutToDisappear(): void {
    this.unsubs.forEach(u => u());
    this.unsubs = [];
  }

  private async loadAll(): Promise<void> {
    this.loading = true;
    this.loadError = '';

    if (!this.auth.isConfigured()) {
      this.loading = false;
      this.refreshing = false;
      this.loadError = 'unconfigured';
      return;
    }

    await this.loadUser();
    await this.loadTopTracks();
    await this.loadRecentlyPlayed();
    await this.loadNewReleases();

    this.loading = false;
    this.refreshing = false;
  }

  private async loadUser(): Promise<void> {
    try {
      const user = await this.api.getCurrentUser();
      this.displayName = user.display_name || user.id;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'profile load failed: %{public}s', (err as Error).message);
    }
  }

  private async loadTopTracks(): Promise<void> {
    try {
      const page = await this.api.getTopTracks('short_term', 20);
      this.topTracks = toPlaybackTracks(page.items);
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'top tracks failed: %{public}s', (err as Error).message);
    }
  }

  private async loadRecentlyPlayed(): Promise<void> {
    try {
      const page = await this.api.getRecentlyPlayed(20);
      this.recentTracks = unwrapTracks(page.items);
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'recently played failed: %{public}s', (err as Error).message);
    }
  }

  private async loadNewReleases(): Promise<void> {
    try {
      const result = await this.api.getNewReleases(10);
      this.newReleases = result.albums.items.map(a => {
        const tile: AlbumTile = {
          id: a.id,
          name: a.name,
          artistName: a.artists.map(x => x.name).join(', '),
          imageUrl: a.images.length > 0 ? a.images[a.images.length - 1].url : '',
          releaseYear: (a.release_date ?? '').slice(0, 4),
        };
        return tile;
      });
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'new releases failed: %{public}s', (err as Error).message);
    }
  }

  private playFrom(tracks: PlaybackTrack[], index: number): void {
    this.player.playQueue(tracks, index);
  }

  private greeting(): string {
    const hour = new Date().getHours();
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  build() {
    if (this.loadError === 'unconfigured') {
      EmptyState({
        title: 'Spotify client id not set',
        detail: 'Register an app at developer.spotify.com/dashboard, add spotube://auth '
          + 'as a redirect URI, then paste the client id into SPOTIFY_CLIENT_ID in '
          + 'SpotifyAuthService.ets.',
        actionLabel: 'Retry',
        onAction: () => this.loadAll(),
      })
    } else {
      Refresh({ refreshing: $$this.refreshing }) {
        Scroll() {
          Column({ space: 20 }) {
            this.header()

            if (this.loading && this.topTracks.length === 0) {
              Column() {
                LoadingProgress()
                  .width(32)
                  .height(32)
                  .color($r('app.color.spotube_green'))
              }
              .width('100%')
              .padding({ top: 60, bottom: 60 })
            } else {
              if (this.recentTracks.length > 0) {
                this.trackSection('Recently played', this.recentTracks)
              }
              if (this.topTracks.length > 0) {
                this.trackSection('Your top tracks', this.topTracks)
              }
              if (this.newReleases.length > 0) {
                this.albumSection('New releases', this.newReleases)
              }
              if (this.recentTracks.length === 0 && this.topTracks.length === 0
                && this.newReleases.length === 0) {
                EmptyState({
                  title: 'Nothing here yet',
                  detail: 'Play something in Spotify and your listening history will show up.',
                  actionLabel: 'Refresh',
                  onAction: () => this.loadAll(),
                })
              }
            }
          }
          .width('100%')
          .padding({ bottom: 24 })
        }
        .width('100%')
        .height('100%')
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
      .onRefreshing(() => this.loadAll())
      .width('100%')
      .height('100%')
    }
  }

  @Builder
  private header() {
    Column({ space: 4 }) {
      Text(this.greeting())
        .fontSize(14)
        .fontColor($r('app.color.text_secondary'))

      Text(this.displayName ? this.displayName : 'SpotTube')
        .fontSize(26)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ left: 16, right: 16, top: 16 })
  }

  @Builder
  private trackSection(title: string, tracks: PlaybackTrack[]) {
    Column({ space: 4 }) {
      Text(title)
        .fontSize(19)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .width('100%')
        .padding({ left: 16, right: 16 })

      Button('Play all')
        .fontSize(12)
        .height(30)
        .backgroundColor($r('app.color.surface_card'))
        .fontColor($r('app.color.spotube_green'))
        .margin({ left: 16, top: 4, bottom: 4 })
        .onClick(() => this.playFrom(tracks, 0))

      ForEach(tracks, (track: PlaybackTrack, index: number) => {
        TrackCard({
          track: track,
          index: index,
          isCurrent: track.id === this.currentTrackId,
          isPlaying: track.id === this.currentTrackId && this.isPlaying,
          onPlay: (t: PlaybackTrack, i: number) => this.playFrom(tracks, i),
        })
      }, (track: PlaybackTrack, index: number) => `${track.id}-${index}`)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private albumSection(title: string, albums: AlbumTile[]) {
    Column({ space: 8 }) {
      Text(title)
        .fontSize(19)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary'))
        .width('100%')

      // Rows rather than a Grid: a Grid is its own scroll container, and nesting
      // one inside this vertical Scroll fights over the gesture.
      ForEach(this.chunk(albums, 2), (pair: AlbumTile[]) => {
        Row({ space: 10 }) {
          ForEach(pair, (album: AlbumTile) => {
            Column() {
              AlbumCard({
                albumId: album.id,
                name: album.name,
                artistName: album.artistName,
                imageUrl: album.imageUrl,
                releaseYear: album.releaseYear,
                onTap: (id: string) => this.openAlbum(id),
              })
            }
            .layoutWeight(1)
          }, (album: AlbumTile) => album.id)

          // Keeps an odd last item from stretching to full width.
          if (pair.length === 1) {
            Column().layoutWeight(1)
          }
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)
      }, (pair: AlbumTile[], index: number) => `row-${index}-${pair[0].id}`)
    }
    .width('100%')
    .padding({ left: 16, right: 16 })
  }

  private chunk(items: AlbumTile[], size: number): AlbumTile[][] {
    const out: AlbumTile[][] = [];
    for (let i = 0; i < items.length; i += size) {
      out.push(items.slice(i, i + size));
    }
    return out;
  }

  private openAlbum(albumId: string): void {
    router.pushUrl({
      url: 'pages/AlbumPage',
      params: { albumId }
    });
  }

  private async loadAlbumAsQueue(albumId: string): Promise<void> {
    try {
      const album = await this.api.getAlbum(albumId);
      const tracks = toPlaybackTracks(album.tracks.items);
      if (tracks.length > 0) this.playFrom(tracks, 0);
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'album load failed: %{public}s', (err as Error).message);
    }
  }
}
