/**
 * Search tab: debounced Spotify search with a single active result type.
 *
 * Searching one type at a time (rather than all four) keeps the response small
 * and the result list unambiguous — Spotify's multi-type search returns four
 * short pages that all need their own "see more" handling.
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

const TAG = 'SearchView';
const DOMAIN = 0x0000;
const DEBOUNCE_MS = 350;
const PAGE_SIZE = 30;

type SearchKind = 'track' | 'album' | 'artist' | 'playlist';

const KIND_LABELS: SearchKind[] = ['track', 'album', 'artist', 'playlist'];

@Component
export struct SearchView {
  @State private query: string = '';
  @State private kind: SearchKind = 'track';
  @State private tracks: PlaybackTrack[] = [];
  @State private albums: SpotifyAlbumSimple[] = [];
  @State private artists: SpotifyArtist[] = [];
  @State private playlists: SpotifyPlaylist[] = [];
  @State private searching: boolean = false;
  @State private searched: boolean = false;
  @State private errorMessage: string = '';
  @State private currentTrackId: string = '';
  @State private isPlaying: boolean = false;

  private api = SpotifyApiService.getInstance();
  private auth = SpotifyAuthService.getInstance();
  private player = PlayerService.getInstance();
  private debounceTimer: number = -1;
  /** Guards against an older response overwriting a newer one. */
  private requestSeq: number = 0;
  private unsubs: (() => void)[] = [];

  aboutToAppear(): void {
    this.unsubs.push(this.player.onCurrentTrackChange(t => {
      this.currentTrackId = t?.id ?? '';
    }));
    this.unsubs.push(this.player.onStateChange(s => {
      this.isPlaying = s === PlayerState.PLAYING;
    }));
  }

  aboutToDisappear(): void {
    if (this.debounceTimer >= 0) clearTimeout(this.debounceTimer);
    this.unsubs.forEach(u => u());
    this.unsubs = [];
  }

  private onQueryChange(value: string): void {
    this.query = value;
    if (this.debounceTimer >= 0) clearTimeout(this.debounceTimer);

    if (!value.trim()) {
      this.reset();
      return;
    }
    this.debounceTimer = setTimeout(() => this.runSearch(), DEBOUNCE_MS);
  }

  private onKindChange(kind: SearchKind): void {
    if (this.kind === kind) return;
    this.kind = kind;
    this.reset();
    if (this.query.trim()) this.runSearch();
  }

  private reset(): void {
    this.requestSeq++; // invalidate anything in flight
    this.tracks = [];
    this.albums = [];
    this.artists = [];
    this.playlists = [];
    this.searched = false;
    this.searching = false;
    this.errorMessage = '';
  }

  private async runSearch(): Promise<void> {
    const term = this.query.trim();
    if (!term) return;

    if (!this.auth.isConfigured()) {
      this.errorMessage = 'unconfigured';
      this.searched = true;
      return;
    }

    const seq = ++this.requestSeq;
    this.searching = true;
    this.errorMessage = '';

    try {
      const result = await this.api.search(term, [this.kind], PAGE_SIZE, 0);
      if (seq !== this.requestSeq) return; // a newer query already superseded this

      switch (this.kind) {
        case 'track':
          this.tracks = toPlaybackTracks(result.tracks ? result.tracks.items : []);
          break;
        case 'album':
          this.albums = result.albums ? result.albums.items : [];
          break;
        case 'artist':
          this.artists = result.artists ? result.artists.items : [];
          break;
        case 'playlist':
          this.playlists = result.playlists ? result.playlists.items : [];
          break;
      }
    } catch (err) {
      if (seq !== this.requestSeq) return;
      this.errorMessage = (err as Error).message;
      hilog.error(DOMAIN, TAG, 'search failed: %{public}s', this.errorMessage);
    } finally {
      if (seq === this.requestSeq) this.searching = false;
      this.searched = true;
    }
  }

  private isEmpty(): boolean {
    switch (this.kind) {
      case 'track': return this.tracks.length === 0;
      case 'album': return this.albums.length === 0;
      case 'artist': return this.artists.length === 0;
      case 'playlist': return this.playlists.length === 0;
      default: return true;
    }
  }

  build() {
    Column() {
      this.searchBar()
      this.kindChips()

      if (this.searching) {
        Column() {
          LoadingProgress()
            .width(30)
            .height(30)
            .color($r('app.color.spotube_green'))
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (!this.searched) {
        Column() {
          EmptyState({
            title: 'Search Spotify',
            detail: 'Tracks are matched against YouTube for playback — no Premium required.',
          })
        }
        .layoutWeight(1)
        .width('100%')
      } else if (this.errorMessage === 'unconfigured') {
        Column() {
          EmptyState({
            title: 'Spotify client id not set',
            detail: 'Set SPOTIFY_CLIENT_ID in SpotifyAuthService.ets to enable search.',
            actionLabel: 'Retry',
            onAction: () => this.runSearch(),
          })
        }
        .layoutWeight(1)
        .width('100%')
      } else if (this.errorMessage) {
        Column() {
          EmptyState({
            title: 'Search failed',
            detail: this.errorMessage,
            actionLabel: 'Retry',
            onAction: () => this.runSearch(),
          })
        }
        .layoutWeight(1)
        .width('100%')
      } else if (this.isEmpty()) {
        Column() {
          EmptyState({
            title: 'No results',
            detail: `Nothing found for "${this.query}".`,
          })
        }
        .layoutWeight(1)
        .width('100%')
      } else {
        this.results()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.surface'))
  }

  @Builder
  private searchBar() {
    Row({ space: 8 }) {
      TextInput({ text: this.query, placeholder: 'Songs, artists, albums…' })
        .layoutWeight(1)
        .height(40)
        .fontSize(14)
        .fontColor($r('app.color.text_primary'))
        .placeholderColor($r('app.color.text_secondary'))
        .backgroundColor($r('app.color.surface_card'))
        .borderRadius(20)
        .padding({ left: 16, right: 16 })
        .onChange((value: string) => this.onQueryChange(value))
        .onSubmit(() => this.runSearch())

      if (this.query) {
        Text('✕')
          .fontSize(14)
          .fontColor($r('app.color.text_secondary'))
          .width(32)
          .height(40)
          .textAlign(TextAlign.Center)
          .onClick(() => {
            this.query = '';
            this.reset();
          })
      }
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 12, bottom: 8 })
  }

  @Builder
  private kindChips() {
    Row({ space: 8 }) {
      ForEach(KIND_LABELS, (kind: SearchKind) => {
        Text(this.labelFor(kind))
          .fontSize(12)
          .fontColor(this.kind === kind ? '#000000' : $r('app.color.text_primary'))
          .backgroundColor(this.kind === kind
            ? $r('app.color.spotube_green')
            : $r('app.color.surface_card'))
          .padding({ left: 14, right: 14, top: 7, bottom: 7 })
          .borderRadius(16)
          .onClick(() => this.onKindChange(kind))
      }, (kind: SearchKind) => kind)
    }
    .width('100%')
    .padding({ left: 16, right: 16, bottom: 8 })
  }

  @Builder
  private results() {
    Scroll() {
      Column() {
        if (this.kind === 'track') {
          Button('Play all')
            .fontSize(12)
            .height(30)
            .backgroundColor($r('app.color.surface_card'))
            .fontColor($r('app.color.spotube_green'))
            .margin({ left: 16, top: 4, bottom: 8 })
            .onClick(() => this.player.playQueue(this.tracks, 0))

          ForEach(this.tracks, (track: PlaybackTrack, index: number) => {
            TrackCard({
              track: track,
              index: index,
              isCurrent: track.id === this.currentTrackId,
              isPlaying: track.id === this.currentTrackId && this.isPlaying,
              onPlay: (t: PlaybackTrack, i: number) => this.player.playQueue(this.tracks, i),
            })
          }, (track: PlaybackTrack, index: number) => `${track.id}-${index}`)
        } else if (this.kind === 'album') {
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
          }, (pair: SpotifyAlbumSimple[], index: number) => `arow-${index}-${pair[0].id}`)
        } else if (this.kind === 'artist') {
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
          }, (pair: SpotifyArtist[], index: number) => `rrow-${index}-${pair[0].id}`)
        } else {
          ForEach(this.playlists, (playlist: SpotifyPlaylist) => {
            this.playlistRow(playlist)
          }, (playlist: SpotifyPlaylist) => playlist.id)
        }
      }
      .width('100%')
      .padding({ left: 16, right: 16, bottom: 24 })
    }
    .layoutWeight(1)
    .width('100%')
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
  }

  @Builder
  private playlistRow(playlist: SpotifyPlaylist) {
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

      Text('▶')
        .fontSize(15)
        .fontColor($r('app.color.spotube_green'))
        .width(36)
        .height(36)
        .textAlign(TextAlign.Center)
    }
    .width('100%')
    .padding({ top: 8, bottom: 8 })
    .onClick(() => this.playPlaylist(playlist.id))
  }

  private labelFor(kind: SearchKind): string {
    switch (kind) {
      case 'track': return 'Tracks';
      case 'album': return 'Albums';
      case 'artist': return 'Artists';
      case 'playlist': return 'Playlists';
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
      this.errorMessage = (err as Error).message;
      hilog.error(DOMAIN, TAG, 'album load failed: %{public}s', this.errorMessage);
    }
  }

  private async playArtist(artistId: string): Promise<void> {
    try {
      const result = await this.api.getArtistTopTracks(artistId);
      const tracks = toPlaybackTracks(result.tracks);
      if (tracks.length > 0) this.player.playQueue(tracks, 0);
    } catch (err) {
      this.errorMessage = (err as Error).message;
      hilog.error(DOMAIN, TAG, 'artist load failed: %{public}s', this.errorMessage);
    }
  }

  private async playPlaylist(playlistId: string): Promise<void> {
    try {
      const page = await this.api.getPlaylistTracks(playlistId, 50, 0);
      // Playlist items can hold null tracks where a song was pulled.
      const tracks = unwrapTracks(page.items);
      if (tracks.length > 0) this.player.playQueue(tracks, 0);
    } catch (err) {
      this.errorMessage = (err as Error).message;
      hilog.error(DOMAIN, TAG, 'playlist load failed: %{public}s', this.errorMessage);
    }
  }
}
