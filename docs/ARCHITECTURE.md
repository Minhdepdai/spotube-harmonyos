# SpotTube HarmonyOS — Technical Architecture (v3, Option A)

## Tổng quan

Port SpotTube sang HarmonyOS API 24, viết bằng ArkTS + ArkUI.
Không dùng Flutter, không dùng Hetu VM. Spotify logic hardcode trực tiếp vào ArkTS services.

> Toàn bộ repo này được viết khi **chưa cài DevEco Studio** — chưa file nào được compile.
> Xem `docs/SESSION_LOG.md` cho danh sách những gì chưa verify được.

---

## Phát hiện từ nghiên cứu source SpotTube v5

SpotTube v5 dùng plugin system "BYOMM" — toàn bộ Spotify logic nằm trong Hetu Script
bytecode (`spotube_plugin.out`), không phải Dart source. Hetu VM không thể port sang
HarmonyOS → **Option A: bỏ Hetu VM, implement Spotify API trực tiếp trong ArkTS.**

Đánh đổi: bản port này **không load được plugin metadata của bên thứ ba**.
Đổi lại toàn bộ audio path đọc được, debug được, không có VM ở giữa.

YouTube engine có 3 backend (youtube_explode_dart / NewPipe / yt-dlp) — tất cả dùng
HTTP thuần. Port thành `YouTubeInnertubeService` trong ArkTS.

---

## Sơ đồ tầng

```
┌─────────────────────────────────────────────────────┐
│                  UI Layer (ArkUI)                    │
│  pages/      SplashPage  LoginPage                  │
│              HomePage (tabs shell)  PlayerPage       │
│  views/      HomeView  SearchView  LibraryView      │
│  components/ TrackCard  PlayerBar  AlbumCard        │
│              ArtistCard  EmptyState                 │
└──────────────────────┬──────────────────────────────┘
                       │ @State mirror + unsubscribe callbacks
                       │ (không dùng AppStorage — mỗi view subscribe
                       │  trực tiếp vào PlayerService)
┌──────────────────────▼──────────────────────────────┐
│               Service Layer (ArkTS)                  │
│                                                     │
│  SpotifyAuthService      ← OAuth PKCE + refresh     │
│  SpotifyApiService       ← REST /v1/* endpoints     │
│  YouTubeInnertubeService ← search + stream URL      │
│  TrackResolver           ← cache + match + dedupe   │
│  PlayerService           ← queue + AVPlayer FSM     │
│  CacheService            ← stream URL, TTL 3h       │
│  KeystoreService         ← token + pending PKCE     │
└──────────────────────┬──────────────────────────────┘
                       │
┌──────────────────────▼──────────────────────────────┐
│           HarmonyOS Platform APIs (API 24)           │
│  @ohos.multimedia.media      (AVPlayer)             │
│  @ohos.net.http                                     │
│  @ohos.data.preferences                             │
│  @ohos.security.cryptoFramework  (SHA256, CSPRNG)   │
│  @ohos.web.webview                                  │
│  @ohos.router                                       │
│  @ohos.util                  (TextEncoder, Base64)  │
│  @kit.AbilityKit             (UIAbility, Want)      │
└─────────────────────────────────────────────────────┘
```

**Không dùng:** `@ohos.data.relationalStore` (chưa cần SQL), `@ohos.security.huks`
(token đang nằm trong preferences — app sandbox, chưa mã hoá; xem TODO).

---

## Luồng phát nhạc (end-to-end)

```
User tap track
      │
      ▼
PlayerService.playQueue(tracks, index)
      │  loadToken++  ← huỷ resolve cũ nếu user skip giữa chừng
      ▼
TrackResolver.resolve(trackId, name, artist, durationMs)
      │
      ├── CacheService.getStream(trackId)
      │       ├── hit & chưa quá 3h → trả về luôn
      │       └── miss / hết hạn ↓
      │
      ├── inFlight Map → nếu đang resolve track này rồi thì chờ chung promise
      │
      ▼
YouTubeInnertubeService.getBestMatchVideoId()
      │  search "${name} ${artist} audio"
      │  ưu tiên channel "- Topic", duration lệch ≤ 10s
      ▼
YouTubeInnertubeService.getStreamUrl(videoId)
      │  streamingData.adaptiveFormats → itag 251 › 140 › 250 › 249
      │  fallback: bitrate cao nhất có url
      ▼
CacheService.saveStream(trackId, info)
      │
      ▼
PlayerService.startStream(info)
      │  AVPlayer.reset() → .url = streamUrl
      │  → 'initialized' → prepare() → 'prepared' → play() → 'playing'
      │
      ├── 'playing' → prefetchUpcoming()  (warm cache bài kế tiếp)
      │
      └── error → TrackResolver.revalidate()  ← 1 lần duy nhất
                    YouTube thu hồi URL trước TTL 3h khá thường xuyên,
                    retry với stream mới trước khi báo lỗi cho user
```

---

## YouTube Innertube (thay youtube_explode_dart)

Dùng YouTube Innertube API v1 — HTTP thuần, không cần Google SDK, không cần API key đăng ký.

Điểm mấu chốt là **client context**. `clientName: "ANDROID"` khiến YouTube trả về
stream URL chơi được trực tiếp — không có `signatureCipher`, tức là không phải
giải mã signature bằng JavaScript. Bỏ được nguyên một subproject reverse-engineering.

**Search:**
```
POST https://www.youtube.com/youtubei/v1/search
Header: User-Agent: com.google.android.youtube/19.09.37 (Linux; U; Android 11)
        X-YouTube-Client-Name: 3
        X-YouTube-Client-Version: 19.09.37
Body:   { query, context: { client: { clientName: "ANDROID",
                                      clientVersion: "19.09.37",
                                      androidSdkVersion: 30 } } }
Response → contents.sectionListRenderer.contents[].itemSectionRenderer
             .contents[].videoRenderer → { videoId, title.runs[].text,
                                           ownerText, lengthText }
```

**Get stream:**
```
POST https://www.youtube.com/youtubei/v1/player
Body: { videoId, context: { ...như trên } }
Response → streamingData.adaptiveFormats[]
             filter mimeType startsWith "audio/"
```

| itag | container | bitrate | ghi chú |
|------|-----------|---------|---------|
| 251  | webm/opus | ~160k   | chất lượng cao nhất |
| 140  | m4a/aac   | ~128k   | decoder hỗ trợ rộng nhất |
| 250  | webm/opus | ~70k    | |
| 249  | webm/opus | ~50k    | |

---

## Spotify OAuth PKCE Flow

```
1. code_verifier  = base64url(CSPRNG 64 bytes)      ← cryptoFramework.createRandom()
2. code_challenge = base64url(SHA256(code_verifier)) ← cryptoFramework.createMd('SHA256')
3. Lưu verifier + state xuống preferences
      → nếu OS giao deep link cho process mới khởi động (cold start),
        verifier vẫn còn, code vẫn đổi được
4. WebView → accounts.spotify.com/authorize?...&code_challenge=...&state=...
5. Callback: spotube://auth?code=XXX&state=YYY
      ├── đường A: WebView.onLoadIntercept bắt được (đang sign-in trong app)
      └── đường B: OS giao qua Want.uri → EntryAbility → SplashPage drain
6. Verify state == state đã lưu (chống CSRF)
7. POST /api/token (grant_type=authorization_code + code_verifier)
8. Lưu access_token / refresh_token / expires_at
9. Auto-refresh khi Date.now() >= expires_at - 60s
      → refreshInFlight promise: nhiều request 401 đồng thời chỉ refresh 1 lần
10. invalid_grant khi refresh → clearTokens() → UI rơi về LoginPage
```

**Lưu ý ArkTS:** `URL` và `URLSearchParams` **không** phải global trong ArkTS runtime
(chúng nằm trong `@ohos.url` với tên `URLParams` và shape khác). Toàn bộ query
build/parse đi qua `utils/query.ets`, viết trên `encodeURIComponent` — chuẩn
ECMAScript, luôn có. Cũng tránh được việc strict URL parser từ chối scheme lạ
như `spotube://`.

---

## Cấu trúc thư mục

```
spotube-harmonyos/
├── AppScope/
│   ├── app.json5                    bundleName, version, icon
│   └── resources/base/
│       ├── element/string.json
│       └── media/app_icon.png       (placeholder)
├── build-profile.json5              SDK level, products, modules
├── hvigorfile.ts
├── hvigor/hvigor-config.json5
├── oh-package.json5
├── LICENSE                          BSD-4-Clause (theo upstream)
├── entry/
│   ├── build-profile.json5          stageMode, obfuscation off
│   ├── hvigorfile.ts
│   ├── oh-package.json5
│   ├── obfuscation-rules.txt
│   └── src/main/
│       ├── module.json5             ability, spotube:// scheme, permissions
│       ├── ets/
│       │   ├── entryability/EntryAbility.ets   bootstrap + deep-link intake
│       │   ├── pages/
│       │   │   ├── SplashPage.ets   drain pending callback → route theo auth
│       │   │   ├── LoginPage.ets    WebView + onLoadIntercept
│       │   │   ├── HomePage.ets     top bar + Tabs + PlayerBar + bottom nav
│       │   │   └── PlayerPage.ets   now playing + seek + queue
│       │   ├── views/
│       │   │   ├── HomeView.ets     top tracks, recently played, new releases
│       │   │   ├── SearchView.ets   debounce 350ms, 1 kind/lần
│       │   │   └── LibraryView.ets  liked / playlists / albums / artists
│       │   ├── components/
│       │   │   ├── TrackCard.ets    (+ optional like toggle)
│       │   │   ├── PlayerBar.ets    mini transport
│       │   │   ├── AlbumCard.ets
│       │   │   ├── ArtistCard.ets
│       │   │   └── EmptyState.ets
│       │   ├── models/PlaybackTrack.ets
│       │   ├── services/
│       │   │   ├── SpotifyAuthService.ets
│       │   │   ├── SpotifyApiService.ets
│       │   │   ├── YouTubeInnertubeService.ets
│       │   │   ├── TrackResolver.ets
│       │   │   ├── PlayerService.ets
│       │   │   ├── CacheService.ets
│       │   │   └── KeystoreService.ets
│       │   └── utils/
│       │       ├── pkce.ets
│       │       ├── query.ets
│       │       └── duration.ets
│       └── resources/base/
│           ├── element/string.json, color.json
│           ├── media/ic_launcher.png, ic_logo.png (placeholder)
│           └── profile/main_pages.json
└── docs/
    ├── ARCHITECTURE.md              [file này]
    └── SESSION_LOG.md               lịch sử quyết định + bug đã sửa
```

`SearchPage` / `LibraryPage` trong scaffold cũ đã bị bỏ làm route riêng — chúng là
tab view bên trong `HomePage`, để giữ state (query search, list đã load) khi chuyển tab.

---

## Mapping SpotTube Flutter → ArkTS

| SpotTube (Flutter/Dart) | HarmonyOS (ArkTS) |
|-------------------------|-------------------|
| `hetu_spotube_plugin` (Spotify bytecode) | `SpotifyApiService` + `SpotifyAuthService` (viết lại từ đầu) |
| `youtube_explode_dart` | `YouTubeInnertubeService` |
| `NewPipeEngine` | `YouTubeInnertubeService` (cùng Innertube API) |
| `YtDlpEngine` | **bỏ** — cần native binary, không port được |
| `media_kit` / `just_audio` | `@ohos.multimedia.media` (AVPlayer) |
| `flutter_secure_storage` | `@ohos.data.preferences` *(chưa mã hoá HUKS — TODO)* |
| `shared_preferences` | `@ohos.data.preferences` |
| `flutter_inappwebview` | `@ohos.web.webview` + `Web` component |
| `Riverpod` state | `@State` local + subscribe/unsubscribe vào singleton service |
| `auto_route` | `@ohos.router` |
| `cached_network_image` | `Image(url)` + `.alt()` (chưa có HTTP cache riêng) |
| `audio_service` (background) | `AVSession` — **chưa làm** |
| `dart:convert` base64Url | `@ohos.util` `Base64Helper` |

---

## Rủi ro & Mitigation

| Rủi ro | Mức | Mitigation |
|--------|-----|-----------|
| Innertube response format thay đổi | Cao | Version-lock client string; parser bọc try/catch trả về list rỗng thay vì crash |
| **Chưa compile lần nào** | Cao | Static check import/export đã chạy; ArkTS strict mode chắc chắn sẽ báo thêm lỗi kiểu |
| AVPlayer không decode được webm/opus | Trung | Thứ tự itag để 140 (m4a) ngay sau 251 — đổi `PREFERRED_ITAGS` là xong |
| YouTube thu hồi stream URL trước TTL 3h | Trung | `TrackResolver.revalidate()` — retry 1 lần với stream mới |
| Spotify PKCE callback bị HarmonyOS chặn | Trung | Đã làm cả 2 đường: WebView intercept + OS deep link |
| YouTube throttle ANDROID client | Trung | Chưa làm — cần thêm WEB client fallback |
| Token chưa mã hoá | Thấp | App sandbox; TODO bọc HUKS AES-256-GCM |
| `compatibleSdkVersion: "24"` bị DevEco từ chối | Thấp | Đổi sang dạng marketing string, vd `"6.0.0(24)"` |

---

## Roadmap

### Phase 1 — Auth + Core API ✅ (code xong, chưa test)
- [x] `utils/pkce.ets` — CSPRNG verifier, SHA256 challenge, base64url
- [x] `utils/query.ets` — thay cho `URL`/`URLSearchParams`
- [x] `KeystoreService.ets` — persist token + pending PKCE
- [x] `SpotifyAuthService.ets` — full PKCE, refresh dedupe, invalid_grant
- [x] `LoginPage.ets` — WebView + intercept `spotube://auth`
- [x] `SpotifyApiService.ets` — search, tracks, albums, artists, playlists, user

### Phase 2 — YouTube + Playback ✅ (code xong, chưa test)
- [x] `YouTubeInnertubeService.ets` — search + player + parser
- [x] `CacheService.ets` — stream cache TTL 3h + invalidate
- [x] `TrackResolver.ets` — cache/dedupe/revalidate/prefetch
- [x] `PlayerService.ets` — queue, shuffle, repeat, AVPlayer FSM
- [x] `PlayerPage.ets` + `PlayerBar.ets`

### Phase 3 — UI Library ✅ (code xong, chưa test)
- [x] `HomePage.ets` — tabs shell, top bar, bottom nav
- [x] `HomeView.ets` — top tracks, recently played, new releases
- [x] `SearchView.ets` — debounce, tracks/albums/artists/playlists
- [x] `LibraryView.ets` — liked (kèm unlike), playlists, albums, artists
- [x] `TrackCard`, `AlbumCard`, `ArtistCard`, `EmptyState`

### Phase 4 — Cần DevEco Studio (chưa bắt đầu)
- [ ] **Compile lần đầu** — sửa lỗi ArkTS strict mode
- [ ] Test parser Innertube với response thật, sửa field name
- [ ] Verify tên API `cryptoFramework` / `Base64Helper` / `AVPlayer`

### Phase 5 — Chức năng còn thiếu (chưa bắt đầu)
- [ ] **Background playback** — `AVSession` + `KEEP_BACKGROUND_RUNNING` + `backgroundModes: ["audioPlayback"]` trong `module.json5` + media notification. *Hiện tại nhạc dừng khi app ra background.*
- [ ] Album / Artist / Playlist detail pages (hiện tap vào là queue tracks luôn)
- [ ] Pagination — mọi list chỉ load trang đầu, chưa có infinite scroll
- [ ] Queue editing — reorder / remove (hiện chỉ có jump-to-index)
- [ ] Like/unlike từ Home & Search (cần `/me/tracks/contains`)
- [ ] HUKS-encrypt token
- [ ] Lyrics (Musixmatch)
- [ ] Downloads + offline cache
- [ ] Stats page
