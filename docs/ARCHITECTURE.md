# SpotTube HarmonyOS — Technical Architecture (v2, Option A)

## Tổng quan

Port SpotTube sang HarmonyOS API 24, viết bằng ArkTS + ArkUI.  
Không dùng Flutter, không dùng Hetu VM. Spotify logic hardcode trực tiếp vào ArkTS services.

---

## Phát hiện từ nghiên cứu source SpotTube v5

SpotTube v5 dùng plugin system "BYOMM" — toàn bộ Spotify logic nằm trong Hetu Script bytecode (`spotube_plugin.out`), không phải Dart. Hetu VM không thể port sang HarmonyOS → **Option A: bỏ Hetu VM, implement Spotify API trực tiếp trong ArkTS.**

YouTube engine có 3 backend (youtube_explode_dart / NewPipe / yt-dlp) — tất cả dùng HTTP thuần. Port thành `YouTubeInnertubeService` trong ArkTS.

---

## Sơ đồ tầng

```
┌─────────────────────────────────────────────────────┐
│                  UI Layer (ArkUI)                   │
│  SplashPage  LoginPage  HomePage  SearchPage        │
│  PlayerPage  LibraryPage  ArtistPage  AlbumPage     │
│  Components: TrackCard, PlayerBar, AlbumCard, ...   │
└──────────────────────┬──────────────────────────────┘
                       │ @State / @Link / AppStorage
┌──────────────────────▼──────────────────────────────┐
│              State Management Layer                  │
│  PlayerState  AuthState  SearchState  LibraryState  │
│  (AppStorage + PersistentStorage)                   │
└──────────────────────┬──────────────────────────────┘
                       │
┌──────────────────────▼──────────────────────────────┐
│               Service Layer (ArkTS)                  │
│                                                     │
│  SpotifyAuthService   ← OAuth PKCE                  │
│  SpotifyApiService    ← REST /v1/* endpoints        │
│  YouTubeInnertubeService ← search + stream URL      │
│  PlayerService        ← AVPlayer wrapper            │
│  CacheService         ← Preferences + RelDB         │
│  KeystoreService      ← secure token storage        │
└──────────────────────┬──────────────────────────────┘
                       │
┌──────────────────────▼──────────────────────────────┐
│           HarmonyOS Platform APIs (API 24)           │
│  @ohos.multimedia.avplayer                          │
│  @ohos.net.http                                     │
│  @ohos.security.keystore                            │
│  @ohos.data.preferences                             │
│  @ohos.data.relationalStore                         │
│  @ohos.web.webview                                  │
└─────────────────────────────────────────────────────┘
```

---

## Luồng phát nhạc (end-to-end)

```
User tap track
      │
      ▼
SpotifyApiService.getTrack(id)
      │ → { name, artists, duration_ms, album }
      ▼
CacheService.getYouTubeUrl(trackId)
      ├── cache hit → skip resolve
      └── cache miss
              │
              ▼
        YouTubeInnertubeService.search(
          "${trackName} ${artistName} audio"
        )
              │ → videoId (best duration match)
              ▼
        YouTubeInnertubeService.getStreamUrl(videoId)
              │ → audio stream URL (itag 251 webm/opus)
              ▼
        CacheService.saveYouTubeUrl(trackId, url)
      │
      ▼
PlayerService.play(streamUrl)
      │ AVPlayer.url = streamUrl → prepare() → play()
      ▼
UI updates via @State / AppStorage
```

---

## YouTube Innertube (thay youtube_explode_dart)

Dùng YouTube Innertube API v1 — HTTP thuần, không cần Google SDK, không cần API key đăng ký.

**Search:**
```
POST https://www.youtube.com/youtubei/v1/search
Body: { query, context: { client: { clientName: "ANDROID", clientVersion: "19.09.37" } } }
Response → parse sectionListRenderer → videoRenderer[] → pick by duration match
```

**Get stream:**
```
POST https://www.youtube.com/youtubei/v1/player
Body: { videoId, context: { client: { clientName: "ANDROID", ... } } }
Response → streamingData.adaptiveFormats[]
  Ưu tiên: itag 251 (webm/opus 160k) → itag 140 (m4a 128k) → itag 250
```

---

## Spotify OAuth PKCE Flow

```
1. Tạo code_verifier (random 64 bytes base64url)
2. code_challenge = SHA256(code_verifier) base64url
3. Mở WebView → accounts.spotify.com/authorize?...&code_challenge=...
4. Callback: spotube://auth?code=XXX
5. POST /api/token (code + code_verifier) → access_token + refresh_token
6. Lưu tokens vào HarmonyOS Keystore
7. Auto-refresh khi expires_at - 60s
```

---

## Cấu trúc thư mục

```
spotube-harmonyos/
├── entry/src/main/ets/
│   ├── entryability/
│   │   └── EntryAbility.ets
│   ├── pages/
│   │   ├── SplashPage.ets
│   │   ├── LoginPage.ets       [TODO]
│   │   ├── HomePage.ets        [TODO]
│   │   ├── SearchPage.ets      [TODO]
│   │   ├── PlayerPage.ets      [TODO]
│   │   └── LibraryPage.ets     [TODO]
│   ├── components/
│   │   ├── TrackCard.ets       [TODO]
│   │   ├── PlayerBar.ets       [TODO]
│   │   ├── AlbumCard.ets       [TODO]
│   │   └── ArtistCard.ets      [TODO]
│   ├── services/
│   │   ├── SpotifyAuthService.ets   [done - skeleton]
│   │   ├── SpotifyApiService.ets    [done - skeleton]
│   │   ├── YouTubeInnertubeService.ets [done - skeleton]
│   │   ├── PlayerService.ets        [done - skeleton]
│   │   ├── CacheService.ets         [TODO]
│   │   └── KeystoreService.ets      [TODO]
│   └── utils/
│       ├── pkce.ets            [TODO - SHA256, base64url]
│       └── duration.ets        [TODO]
└── docs/
    └── ARCHITECTURE.md         [this file]
```

---

## Mapping SpotTube Flutter → ArkTS

| SpotTube (Flutter/Dart) | HarmonyOS (ArkTS) |
|-------------------------|-------------------|
| `hetu_spotube_plugin` (Spotify) | `SpotifyApiService` + `SpotifyAuthService` |
| `youtube_explode_dart` | `YouTubeInnertubeService` |
| `NewPipeEngine` | `YouTubeInnertubeService` (same Innertube API) |
| `media_kit` / `just_audio` | `@ohos.multimedia.avplayer` |
| `flutter_secure_storage` | `@ohos.security.keystore` |
| `shared_preferences` | `@ohos.data.preferences` |
| `flutter_inappwebview` | `@ohos.web.webview` |
| `Riverpod` state | `AppStorage` + `@State/@Link` |
| `auto_route` | `@ohos.router` |
| `cached_network_image` | `Image` + custom HTTP cache |

---

## Rủi ro & Mitigation

| Rủi ro | Mức | Mitigation |
|--------|-----|-----------|
| YouTube Innertube response format thay đổi | Cao | Version-lock client string, monitor |
| Spotify PKCE callback bị chặn bởi HarmonyOS | Trung | Test custom scheme `spotube://` ngay Phase 1 |
| AVPlayer không hỗ trợ webm/opus | Trung | Fallback sang itag 140 (m4a) |
| YouTube throttling ANDROID client | Trung | Rotate user-agent, thêm WEB client fallback |
| Keystore API khác nhau giữa device | Thấp | Wrap trong try/catch → fallback preferences |

---

## Roadmap

### Phase 1 — Auth + Core API (tuần 1-2)
- [ ] `pkce.ets` — SHA256 + base64url utils
- [ ] `KeystoreService.ets` — secure token storage
- [ ] `SpotifyAuthService` — complete OAuth PKCE
- [ ] `LoginPage.ets` — WebView OAuth flow
- [ ] `SpotifyApiService` — search, track, library endpoints

### Phase 2 — YouTube + Playback (tuần 3-4)
- [ ] `YouTubeInnertubeService` — search + stream URL resolve
- [ ] `CacheService` — YouTube URL cache + track metadata cache
- [ ] `PlayerService` — complete AVPlayer integration
- [ ] `PlayerPage.ets` + `PlayerBar.ets`

### Phase 3 — UI Library (tuần 5-6)
- [ ] `HomePage` — featured + new releases
- [ ] `SearchPage` — tracks/albums/artists tabs
- [ ] `LibraryPage` — liked songs + playlists
- [ ] `TrackCard`, `AlbumCard`, `ArtistCard` components

### Phase 4 — Polish (tuần 7-8)
- [ ] Queue management
- [ ] Lyrics (Musixmatch API)
- [ ] Dark theme (Spotify black #121212)
- [ ] Offline cache
- [ ] Stats page
