# SpotTube HarmonyOS — Technical Architecture

## Overview

Port của SpotTube (Flutter) sang HarmonyOS API 24, dùng ArkTS + ArkUI.
Không dùng flutter-ohos do dependency phức tạp — rewrite native layer, giữ logic core.

---

## Sơ đồ tầng

```
┌─────────────────────────────────────────┐
│           UI Layer (ArkUI/ArkTS)        │
│  Pages: Home, Search, Player, Library   │
│  Components: TrackCard, PlayerBar, ...  │
└────────────────┬────────────────────────┘
                 │
┌────────────────▼────────────────────────┐
│         Service Layer (ArkTS)           │
│  SpotifyAuthService  (OAuth PKCE)       │
│  SpotifyApiService   (REST)             │
│  YouTubeResolverService (HTTP scrape)   │
│  PlayerService       (AVPlayer wrap)    │
│  CacheService        (RelDB / prefs)    │
└────────────────┬────────────────────────┘
                 │
┌────────────────▼────────────────────────┐
│         HarmonyOS Platform APIs         │
│  AVPlayer  │  PreferencesDB  │  HTTP    │
│  Keystore  │  DLP-safe Store │  OAuth   │
└─────────────────────────────────────────┘
```

---

## Module Map

| Module | Mô tả | Thay thế Flutter pkg |
|--------|-------|----------------------|
| `entry` | App shell, routing, HAP entry | - |
| `spotube_core` | Business logic thuần TS (không phụ thuộc platform) | Dart models/logic |
| `bridge/flutter_ohos` | (Tương lai) Nếu muốn giữ Flutter UI | flutter-ohos |
| `bridge/native_modules` | Native HarmonyOS wrappers | just_audio, media_kit |

---

## Luồng phát nhạc

```
User chọn track
    │
    ▼
SpotifyApiService.getTrack(id)
    │ trả về metadata (tên, artist, thumbnail)
    ▼
YouTubeResolverService.resolve(query)
    │ HTTP request tới youtube (không cần Google SDK)
    │ parse response → stream URL
    ▼
PlayerService.play(streamUrl)
    │ dùng AVPlayer (HarmonyOS native)
    ▼
UI cập nhật state qua @State / @Link
```

---

## Auth Flow (Spotify OAuth PKCE)

```
App start
    │
    ▼
KeystoreService.getToken()
    ├── Có token + chưa hết hạn → skip
    └── Hết hạn / không có
            │
            ▼
        Mở WebView → accounts.spotify.com/authorize
            │ callback uri: spotube://auth
            ▼
        Nhận code → exchange lấy access_token + refresh_token
            │
            ▼
        KeystoreService.save(tokens) → HarmonyOS Keystore API
```

---

## Rủi ro kỹ thuật & Giải pháp

| Rủi ro | Mức độ | Giải pháp |
|--------|--------|-----------|
| YouTube URL parse thay đổi | Cao | Dùng youtube-dl style innertube API |
| Spotify rate limit | Trung bình | Cache aggressive + exponential backoff |
| AVPlayer codec support | Trung bình | Test với DASH/HLS stream từ YT |
| HarmonyOS WebView OAuth redirect | Thấp | Dùng custom scheme `spotube://` |
| Không có Google Play Services | N/A | youtube_explode logic thuần HTTP → không cần GPS |

---

## Tech Stack

- **Language**: ArkTS (TypeScript superset)
- **UI**: ArkUI declarative
- **HTTP**: `@ohos.net.http`
- **Audio**: `@ohos.multimedia.avplayer`
- **Storage**: `@ohos.data.preferences` + `@ohos.security.keystore`
- **Target**: HarmonyOS API 24+
- **IDE**: DevEco Studio (cần cài để build/run)

---

## Roadmap

### Phase 1 — Foundation (tuần 1-2)
- [ ] Project structure + HAP config
- [ ] Spotify OAuth PKCE
- [ ] Basic Spotify API calls (search, track, playlist)

### Phase 2 — Playback (tuần 3-4)
- [ ] YouTube resolver service
- [ ] AVPlayer integration
- [ ] Player UI (seekbar, controls)

### Phase 3 — Library (tuần 5-6)
- [ ] Liked songs, playlists, albums
- [ ] Offline cache
- [ ] Search UI

### Phase 4 — Polish
- [ ] Dark/light theme
- [ ] Lyrics (từ Musixmatch API)
- [ ] Queue management
