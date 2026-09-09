# SpotTube HarmonyOS — Technical Context

## Project Status
**Phase:** Code xong, chưa compile lần nào. Cần DevEco Studio để test.

**Location:** `D:\workspace\spotube-harmonyos`

## Architecture (Option A — Native ArkTS)
- **No Flutter, no Hetu VM** — Spotify API hardcode trực tiếp trong ArkTS
- **No YouTube SDK** — Innertube API gọi trực tiếp qua HTTP, dùng ANDROID client để bypass signature cipher
- **HarmonyOS API 24** — ArkTS + ArkUI

## Stack
```
UI:        pages/ views/ components/ (ArkUI declarative)
Services:  SpotifyAuthService (OAuth PKCE)
           SpotifyApiService (REST v1)
           YouTubeInnertubeService (search + stream)
           TrackResolver (cache + match + dedupe)
           PlayerService (queue + AVPlayer FSM)
           CacheService (TTL 3h)
           KeystoreService (Preferences — chưa HUKS)
Utils:     pkce.ets query.ets duration.ets
```

## Known Unverified Components (CRITICAL)
1. **Innertube parsers** — field names chưa test với response thật
2. **cryptoFramework API** — `createMd`, `createRandom`, `Base64Helper` chưa verify
3. **AVPlayer state machine** — timing `reset()` → `url` assignment chưa test
4. **`compatibleSdkVersion: "24"`** — DevEco có thể reject, cần đổi thành marketing string

## Missing Features
- ❌ Background playback (`AVSession` + `KEEP_BACKGROUND_RUNNING`)
- ❌ Album/Artist/Playlist detail pages
- ❌ Pagination (infinite scroll)
- ❌ HUKS token encryption
- ❌ Downloads, lyrics, offline

## Build Requirements
- DevEco Studio NEXT (harmonyos.developer.huawei.com)
- Spotify Developer app registered → paste client ID vào `entry/src/main/ets/services/SpotifyAuthService.ets:24`
- Redirect URI: `spotube://auth`

## File Structure
```
entry/src/main/
├── ets/
│   ├── entryability/EntryAbility.ets
│   ├── pages/ (SplashPage, LoginPage, HomePage, PlayerPage)
│   ├── views/ (HomeView, SearchView, LibraryView)
│   ├── components/ (PlayerBar, TrackCard, AlbumCard, ArtistCard, EmptyState)
│   ├── services/ (7 services)
│   ├── models/PlaybackTrack.ets
│   └── utils/ (pkce, query, duration)
├── module.json5 (permissions: INTERNET, GET_NETWORK_INFO, MEDIA_LOCATION)
└── resources/
```

## Next Actions (Priority Order)
1. **Compile lần đầu** — fix ArkTS strict-mode errors
2. **Test Innertube parser** — dump JSON response, fix field names
3. **Verify cryptoFramework + Base64Helper** API names
4. **Test AVPlayer FSM** trên device/emulator
5. **Implement background playback** — AVSession + permissions
6. **Detail pages** — Album/Artist/Playlist
7. **Pagination** — SpotifyApiService.getNext() + UI infinite scroll
8. **HUKS encryption** — wrap token storage

## Constraints
- Không dùng Hetu VM (lý do: xem docs/SESSION_LOG.md §2)
- ANDROID client cho YouTube (lý do: bypass signature cipher)
- Singleton services (không DI — đơn giản cho quy mô hiện tại)

## Multi-Agent Workflow
Project dùng nhiều AI agent, mỗi agent có strength riêng:
- **Claude Opus 5 / Sonnet** — architecture, complex logic, debugging
- **DeepSeek V4 Pro** — code generation, refactoring
- **Gemini 3.8 Flash** — fast iteration, small fixes
- **Codex (GPT 5.6)** — code review, optimization
- **GLM 5.3 Flash** — documentation, comments

Xem `docs/TASKS.md` để biết task assignment.
