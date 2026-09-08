/**
 * Library tab: the user's saved music, segmented by collection type.
 *
 * Sections load on first selection and are then cached in component state, so
 * flipping between tabs doesn't re-hit the API unless the user pulls to refresh.
 */

import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  SpotifyAlbumSimple,
  SpotifyApiService,
  SpotifyArtist,
  SpotifyPlaylist,
} from '../services/SpotifyApiService';
import { SpotifyAuthService } from '../services/SpotifyAuthService';
import { PlayerService, PlayerState } from '../services/PlayerService';
import { PlaybackTrack, toPlaybackTracks, unwrapTracks } from '../models/PlaybackTrack';
import { TrackCard } from '../components/TrackCard';
import { AlbumCard } from '../components/AlbumCard';
import { ArtistCard } from '../components/ArtistCard';
import { EmptyState } from '../components/EmptyState';

const TAG = 'LibraryView';
const DOMAIN = 0x0000;
const PAGE_SIZE = 50;

type LibrarySection = 'liked' | 'playlists' | 'albums' | 'artists';

const SECTIONS: LibrarySection[] = ['liked', 'playlists', 'albums', 'artists'];

@Component
export struct LibraryView {
  @State private section: LibrarySection = 'liked';
  @State private likedTracks: PlaybackTrack[] = [];
  @State private playlists: SpotifyPlaylist[] = [];
  @State private albums: SpotifyAlbumSimple[] = [];
  @State private artists: SpotifyArtist[] = [];
  @State private loading: boolean = false;
  @State private refreshing: boolean = false;
  @State private errorMessage: string = '';
  @State private currentTrackId: string = '';
  @State private isPlaying: boolean = false;

  /** Which sections have already been fetched at least once. */
  private loaded: Record<string, boolean> = {};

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
    this.loadSection(this.section, true);
  }

  aboutToDisappear(): void {
    this.unsubs.forEach(u => u());
    this.unsubs = [];
  }

  private onSelect(section: LibrarySection): void {
    if (this.section === section) return;
    this.section = section;
    this.errorMessage = '';
    this.loadSection(section, false);
  }

  private async loadSection(section: LibrarySection, force: boolean): Promise<void> {
    if (!force && this.loaded[section]) return;

    if (!this.auth.isConfigured()) {
      this.errorMessage = 'unconfigured';
      return;
    }

    this.loading = true;
    this.errorMessage = '';

    try {
      switch (section) {
        case 'liked': {
          const page = await this.api.getLikedTracks(PAGE_SIZE, 0);
          this.likedTracks = unwrapTracks(page.items);
          break;
        }
        case 'playlists': {
          const page = await this.api.getUserPlaylists(PAGE_SIZE, 0);
          this.playlists = page.items;
          break;
        }
        case 'albums': {
          const page = await this.api.getSavedAlbums(PAGE_SIZE, 0);
          this.albums = page.items.map(entry => entry.album);
          break;
        }
        case 'artists': {
          const result = await this.api.getFollowedArtists(PAGE_SIZE);
          this.artists = result.artists.items;
          break;
        }
      }
      this.loaded[section] = true;
    } catch (err) {
      this.errorMessage = (err as Error).message;
      hilog.error(DOMAIN, TAG, '%{public}s load failed: %{public}s', section, this.errorMessage);
    } finally {
      this.loading = false;
      this.refreshing = false;
    }
  }

  private async unlike(track: PlaybackTrack): Promise<void> {
    // Remove from the list first so the UI responds immediately, then reconcile.
    const before = this.likedTracks;
    this.likedTracks = before.filter(t => t.id !== track.id);
    try {
      await this.api.unlikeTracks([track.id]);
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'unlike failed: %{public}s', (err as Error).message);
      this.likedTracks = before;
    }
  }

  private labelFor(section: LibrarySection): string {
    switch (section) {
      case 'liked': return 'Liked';
      case 'playlists': return 'Playlists';
      case 'albums': return 'Albums';
      case 'artists': return 'Artists';
      default: return '';
    }
  }

  private isCurrentSectionEmpty(): boolean {
    switch (this.section) {
      case 'liked': return this.likedTracks.length === 0;
      case 'playlists': return this.playlists.length === 0;
      case 'albums': return this.albums.length === 0;
      case 'artists': return this.artists.length === 0;
      default: return true;
    }
  }

  build() {
    Column() {
      Row({ space: 8 }) {
        ForEach(SECTIONS, (section: LibrarySection) => {
          Text(this.labelFor(section))
            .fontSize(12)
            .fontColor(this.section === section ? '#000000' : $r('app.color.text_primary'))
            .backgroundColor(this.section === section
              ? $r('app.color.spotube_green')
              : $r('app.color.surface_card'))
            .padding({ left: 14, right: 14, top: 7, bottom: 7 })
            .borderRadius(16)
            .onClick(() => this.onSelect(section))
        }, (section: LibrarySection) => section)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 10 })

      if (this.loading) {
        Column() {
          LoadingProgress()
            .width(30)
            .height(30)
            .color($r('app.color.spotube_green'))
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.errorMessage === 'unconfigured') {
        Column() {
          EmptyState({
            title: 'Spotify client id not set',
            detail: 'Set SPOTIFY_CLIENT_ID in SpotifyAuthService.ets to see your library.',
            actionLabel: 'Retry',
            onAction: () => this.loadSection(this.section, true),
          })
        }
        .layoutWeight(1)
        .width('100%')
      } else if (this.errorMessage) {
        Column() {
          EmptyState({
            title: 'Could not load library',
            detail: this.errorMessage,
            actionLabel: 'Retry',
            onAction: () => this.loadSection(this.section, true),
          })
        }
        .layoutWeight(1)
        .width('100%')
      } else {
        Refresh({ refreshing: $$this.refreshing }) {
          Scroll() {
            Column() {
              if (this.isCurrentSectionEmpty()) {
                EmptyState({
                  title: this.emptyTitle(),
                  detail: this.emptyDetail(),
                })
              } else if (this.section === 'liked') {
                this.likedList()
              } else if (this.section === 'playlists') {
                this.playlistList()
              } else if (this.section === 'albums') {
                this.albumGrid()
              } else {
                this.artistGrid()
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
        .onRefreshing(() => this.loadSection(this.section, true))
        .layoutWeight(1)
        .width('100%')
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.surface'))
  }

  @Builder
  private likedList() {
    Column({ space: 2 }) {
      Row() {
        Text(`${this.likedTracks.length} liked songs`)
          .fontSize(13)
          .fontColor($r('app.color.text_secondary'))
          .layoutWeight(1)

        Button('Play all')
          .fontSize(12)
          .height(30)
          .backgroundColor($r('app.color.surface_card'))
          .fontColor($r('app.color.spotube_green'))
          .onClick(() => this.player.playQueue(this.likedTracks, 0))
      }
      .width('100%')
      .padding({ left: 16, right: 16, bottom: 8 })

      ForEach(this.likedTracks, (track: PlaybackTrack, index: number) => {
        TrackCard({
          track: track,
          index: index,
          isCurrent: track.id === this.currentTrackId,
          isPlaying: track.id === this.currentTrackId && this.isPlaying,
          showLike: true,
          liked: true,
          onPlay: (t: PlaybackTrack, i: number) => this.player.playQueue(this.likedTracks, i),
          onToggleLike: (t: PlaybackTrack) => this.unlike(t),
        })
      }, (track: PlaybackTrack, index: number) => `liked-${track.id}-${index}`)
    }
    .width('100%')
  }

  @Builder
  private playlistList() {
    Column() {
      ForEach(this.playlists, (playlist: SpotifyPlaylist) => {
        Row({ space: 12 }) {
          if (playlist.images.length > 0) {
            Image(playlist.images[0].url)
              .width(52)
              .height(52)
              .borderRadius(4)
              .objectFit(ImageFit.Cover)
              .alt($r('app.media.ic_logo'))
          } else {
            Column()
              .width(52)
              .height(52)
              .borderRadius(4)
              .backgroundColor($r('app.color.surface_card'))
          }

          Column({ space: 4 }) {
            Text(playlist.name)
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_primary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })

            Text(`${playlist.tracks?.total ?? 0} tracks • ${playlist.owner?.display_name ?? ''}`)
              .fontSize(12)
              .fontColor($r('app.color.text_secondary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 8, bottom: 8 })
        .onClick(() => this.playPlaylist(playlist.id))
      }, (playlist: SpotifyPlaylist) => playlist.id)
    }
    .width('100%')
  }

  @Builder
  private albumGrid() {
    Column({ space: 10 }) {
      ForEach(this.chunk(this.albums, 2), (pair: SpotifyAlbumSimple[]) => {
        Row({ space: 10 }) {
          ForEach(pair, (album: SpotifyAlbumSimple) => {
            Column() {
              AlbumCard({
                albumId: album.id,
                name: album.name,
                artistName: album.artists.map(a => a.name).join(', '),
                imageUrl: album.images.length > 0 ? album.images[album.images.length - 1].url : '',
                releaseYear: (album.release_date ?? '').slice(0, 4),
                onTap: (id: string) => this.playAlbum(id),
              })
            }
            .layoutWeight(1)
          }, (album: SpotifyAlbumSimple) => album.id)

          if (pair.length === 1) {
            Column().layoutWeight(1)
          }
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)
      }, (pair: SpotifyAlbumSimple[], index: number) => `lib-arow-${index}-${pair[0].id}`)
    }
    .width('100%')
    .padding({ left: 16, right: 16 })
  }

  @Builder
  private artistGrid() {
    Column({ space: 10 }) {
      ForEach(this.chunk(this.artists, 2), (pair: SpotifyArtist[]) => {
        Row({ space: 10 }) {
          ForEach(pair, (artist: SpotifyArtist) => {
            Column() {
              ArtistCard({
                artistId: artist.id,
                name: artist.name,
                imageUrl: artist.images.length > 0 ? artist.images[artist.images.length - 1].url : '',
                followers: artist.followers?.total ?? 0,
                onTap: (id: string) => this.playArtist(id),
              })
            }
            .layoutWeight(1)
          }, (artist: SpotifyArtist) => artist.id)

          if (pair.length === 1) {
            Column().layoutWeight(1)
          }
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)
      }, (pair: SpotifyArtist[], index: number) => `lib-rrow-${index}-${pair[0].id}`)
    }
    .width('100%')
    .padding({ left: 16, right: 16 })
  }

  private emptyTitle(): string {
    switch (this.section) {
      case 'liked': return 'No liked songs';
      case 'playlists': return 'No playlists';
      case 'albums': return 'No saved albums';
      case 'artists': return 'No followed artists';
      default: return 'Nothing here';
    }
  }

  private emptyDetail(): string {
    switch (this.section) {
      case 'liked': return 'Songs you like in Spotify will appear here.';
      case 'playlists': return 'Playlists you create or follow will appear here.';
      case 'albums': return 'Albums you save in Spotify will appear here.';
      case 'artists': return 'Artists you follow in Spotify will appear here.';
      default: return '';
    }
  }

  private chunk<T>(items: T[], size: number): T[][] {
    const out: T[][] = [];
    for (let i = 0; i < items.length; i += size) {
      out.push(items.slice(i, i + size));
    }
    return out;
  }

  private async playAlbum(albumId: string): Promise<void> {
    try {
      const album = await this.api.getAlbum(albumId);
      const tracks = toPlaybackTracks(album.tracks.items);
      if (tracks.length > 0) this.player.playQueue(tracks, 0);
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'album load failed: %{public}s', (err as Error).message);
    }
  }

  private async playArtist(artistId: string): Promise<void> {
    try {
      const result = await this.api.getArtistTopTracks(artistId);
      const tracks = toPlaybackTracks(result.tracks);
      if (tracks.length > 0) this.player.playQueue(tracks, 0);
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'artist load failed: %{public}s', (err as Error).message);
    }
  }

  private async playPlaylist(playlistId: string): Promise<void> {
    try {
      const page = await this.api.getPlaylistTracks(playlistId, PAGE_SIZE, 0);
      const tracks = unwrapTracks(page.items);
      if (tracks.length > 0) this.player.playQueue(tracks, 0);
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'playlist load failed: %{public}s', (err as Error).message);
    }
  }
}
