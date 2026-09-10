# SpotTube HarmonyOS — Technical Context

## Project Status
**Phase:** Compile sạch (`assembleHap` PASS, 0 error). Chưa sign, chưa chạy trên device.

**Location:** `D:\workspace\spotube-harmonyos`

Build cuối verify bằng clean build (không phải incremental cache):
`BUILD SUCCESSFUL`, output `entry/build/default/outputs/default/entry-default-unsigned.hap`.
Còn 84 warning, tất cả non-blocking — xem §Warnings.

## Architecture (Option A — Native ArkTS)
- **No Flutter, no Hetu VM** — Spotify API hardcode trực tiếp trong ArkTS
- **No YouTube SDK** — Innertube API gọi trực tiếp qua HTTP, dùng ANDROID client để bypass signature cipher
- **HarmonyOS API 24** (`compatibleSdkVersion`/`targetSdkVersion` = `"6.1.1(24)"`) — ArkTS + ArkUI

## Stack
```
UI:        pages/ (9) views/ (3) components/ (5) — ArkUI declarative
Services:  SpotifyAuthService (OAuth PKCE)
           SpotifyApiService (REST v1)
           YouTubeInnertubeService (search + stream)
           TrackResolver (cache + match + dedupe)
           PlayerService (queue + AVPlayer FSM)
           CacheService (TTL 3h)
           KeystoreService (Preferences + in-memory mirror)
           HuksService (⚠ STUB — xem §Security)
Utils:     pkce.ets query.ets duration.ets
Models:    PlaybackTrack.ets
```

## 🔴 Blockers trước khi chạy được trên device

### 1. HAP chưa sign — thiếu link `signingConfig` vào product
`build-profile.json5` CÓ block `signingConfigs: [{ "name": "default", ... }]` và cert
files tồn tại thật ở `~/.ohos/config/default_spotube-harmonyos_hUTuQ...` (.cer/.p12/.p7b).
Nhưng `products[0]` **thiếu key `"signingConfig": "default"`**, nên hvigor không nối
được → `WARN: No signingConfig found for product default`.

Fix 1 dòng, thêm vào trong object product:
```json5
"products": [{
  "name": "default",
  "signingConfig": "default",   // ← dòng này đang thiếu
  "compatibleSdkVersion": "6.1.1(24)",
  ...
}]
```
Hoặc DevEco Studio → File → Project Structure → Signing Configs → tick "Automatically
generate signature" (cần đăng nhập Huawei developer account).

### 2. Cert paths hardcode `C:\Users\buing\...`
Build sẽ fail trên máy khác (kể cả MacBook). Cần đổi sang relative path hoặc
generate lại signing config per-machine.

## 🟡 Security

### HUKS đang là stub — token lưu plaintext
`services/HuksService.ets` bị stub thành passthrough: `encrypt()` trả về nguyên input.
Lý do: ~21 lỗi API HUKS không verify được nếu không có device.

**Hậu quả:** Spotify access/refresh token nằm KHÔNG mã hoá trong file preferences.
App sandbox vẫn chặn app khác đọc, nhưng lớp hardening chống rooted device (mục tiêu
ban đầu của HUKS) đã mất. Phải restore HUKS thật khi confirm được API trên device.

### Signing material + client ID đang commit vào git
`build-profile.json5` được track và chứa `keyPassword`/`storePassword` + cert path.
`.gitignore` của chính project ghi rõ: *"Secrets — never commit a real Spotify client
id or signing material."*

Mức độ: các password là blob DevEco đã obfuscate (`0000001B...`), KHÔNG phải plaintext,
nên không dùng trực tiếp được từ máy khác. Vấn đề thật là sai policy + build không
portable.

Client ID `c8454123e8eb465790cf62a466a5594a` là PKCE public client (không có secret)
nên embed trong binary mobile là đúng chuẩn OAuth — không phải leak.

## Known Unverified Components

| # | Component | Status |
|---|---|---|
| 1 | **Innertube parsers** | ❌ CHƯA verify — field names trong `parseSearchResults` / `parseBestAudioStream` vẫn là đoán. **Rủi ro runtime cao nhất.** |
| 2 | **cryptoFramework API** | ✅ Compile-verified với API 24 SDK (2026-09-10). `createMd('SHA256')`, `createRandom().generateRandomSync()`, `util.Base64Helper().encodeToStringSync()`, `util.TextEncoder().encodeInto()` đều type-check, không deprecation warning. Runtime vẫn chưa test. |
| 3 | **AVPlayer state machine** | ⚠ Code đúng theo FSM (`reset()` → `url` → `initialized` → `prepare()` → `prepared` → `play()`), nhưng timing thật chưa test trên device. |
| 4 | **`compatibleSdkVersion`** | ✅ RESOLVED — `"6.1.1(24)"` build được. |

## Missing Features
- ❌ Background playback — confirmed KHÔNG có `AVSession`, `KEEP_BACKGROUND_RUNNING`,
  hay `backgroundTaskManager` ở bất kỳ đâu. Audio sẽ dừng khi app xuống background.
- ❌ Pagination (infinite scroll)
- ❌ Downloads, lyrics, offline
- ✅ ~~Album/Artist/Playlist detail pages~~ — ĐÃ CÓ (AlbumPage, ArtistPage, PlaylistPage,
  QueuePage, SettingsPage)

## Build Requirements
- DevEco Studio NEXT (harmonyos.developer.huawei.com), SDK 6.1.1 / API 24
- Spotify client ID: ĐÃ SET tại `entry/src/main/ets/services/SpotifyAuthService.ets:18`
  (`SPOTIFY_CLIENT_ID`). `isConfigured()` check non-empty — 3 view Home/Search/Library
  gate qua nó, nếu false sẽ hiện 'unconfigured' và KHÔNG gọi API.
- Redirect URI: `spotube://auth` — wired qua `module.json5` → `skills[].uris` →
  `EntryAbility.onCreate`/`onNewWant` → `SpotifyAuthService.pendingCallback`

### CLI build (không cần mở DevEco UI)
Chạy từ `D:\workspace\spotube-harmonyos`:
```bash
DEVECO_SDK_HOME="C:\Program Files\Huawei\DevEco Studio\sdk" \
  "/c/Program Files/Huawei/DevEco Studio/tools/node/node.exe" \
  "/c/Program Files/Huawei/DevEco Studio/tools/hvigor/bin/hvigorw.js" \
  --mode module -p module=entry@default -p product=default \
  -p requiredDeviceType=phone assembleHap --analyze=normal --parallel --no-daemon
```
Bỏ `--incremental`: build incremental báo `UP-TO-DATE :entry:default@CompileArkTS`
và bỏ qua compile thật → kết quả PASS giả. Muốn verify thì `hvigorw.js clean` trước.

## Warnings (84, tất cả non-blocking)
| Count | Warning |
|---|---|
| 50 | `Function may throw exceptions. Special handling is required.` — advisory trên async SDK call |
| 17 | `'pushUrl' has been deprecated.` |
| 6 | `'replaceUrl' has been deprecated.` |
| 5 | `'back' has been deprecated.` |
| 4 | `'getParams' has been deprecated.` |
| 1 | `'showToast' has been deprecated.` |
| 1 | `'getLength' has been deprecated.` |

34 warning deprecated là `@ohos.router` → cần migrate sang `Navigation`/`NavPathStack`.

## File Structure
```
entry/src/main/
├── ets/
│   ├── entryability/EntryAbility.ets
│   ├── pages/ (SplashPage, LoginPage, HomePage, PlayerPage,
│   │           AlbumPage, ArtistPage, PlaylistPage, QueuePage, SettingsPage)
│   ├── views/ (HomeView, SearchView, LibraryView)
│   ├── components/ (PlayerBar, TrackCard, AlbumCard, ArtistCard, EmptyState)
│   ├── services/ (8: SpotifyAuth, SpotifyApi, YouTubeInnertube, TrackResolver,
│   │              Player, Cache, Keystore, Huks)
│   ├── models/PlaybackTrack.ets
│   └── utils/ (pkce, query, duration)
├── module.json5 (permissions: INTERNET, GET_NETWORK_INFO, MEDIA_LOCATION)
└── resources/  (main_pages.json đăng ký đủ 9 page)
```

## Next Actions (Priority Order)
1. **Sign HAP** — thêm `"signingConfig": "default"` vào product (§Blockers #1)
2. **Install lên device/emulator** — first real runtime test
3. **Test Innertube parser** — dump JSON response thật, fix field names (rủi ro cao nhất)
4. **Test AVPlayer FSM** — verify timing `reset()` → `url`
5. **Test OAuth PKCE round-trip** — deep link `spotube://auth` về đúng, token lưu được
6. **Restore HUKS** — thay stub bằng encryption thật (§Security)
7. **Implement background playback** — AVSession + `KEEP_BACKGROUND_RUNNING` + permission
8. **Pagination** — `SpotifyApiService.getNext()` + UI infinite scroll
9. **Cleanup** — migrate `@ohos.router` → `Navigation`, bỏ cert path hardcode

## Constraints
- Không dùng Hetu VM (lý do: xem docs/SESSION_LOG.md §2)
- ANDROID client cho YouTube (lý do: bypass signature cipher)
- Singleton services (không DI — đơn giản cho quy mô hiện tại)

## ArkTS strict-mode gotchas (đã gặp, tránh lặp lại)
Những rule này gây ra phần lớn trong 92 lỗi compile đã fix:
- `JSON.parse` trả `object`; **cấm** cast `object → string|number` kể cả có `| undefined`.
  Phải narrow bằng `typeof` — xem `asString`/`asNumber` trong YouTubeInnertubeService.
- `arkts-no-untyped-obj-literals`: object literal typed as `Record<K,V>` bị reject.
  Dùng gán từng key: `const r: Record<string,string> = {}; r['k'] = 'v';`
- `arkts-no-is`: cấm type-guard predicate (`x is T`). Thay bằng vòng lặp explicit.
- `arkts-no-structural-typing`: interface không assignable theo shape, phải đúng type.
- `@Event` decorator chỉ hoạt động với `@ComponentV2`; trong `@Component` V1 dùng
  callback property có default (`onSelect: () => void = () => {}`).
- `tabIndex` đụng attribute built-in của component (`(index: number) => CommonAttribute`)
  → đặt tên khác.
- `router.getLength()` trả **string**, không phải number → cần `parseInt()`.
- `@Builder` method phải gọi đúng tên đã khai báo.

## Multi-Agent Workflow
Project dùng nhiều AI agent, mỗi agent có strength riêng:
- **Claude Opus 5 / Sonnet** — architecture, complex logic, debugging
- **DeepSeek V4 Pro** — code generation, refactoring
- **Gemini 3.8 Flash** — fast iteration, small fixes
- **Codex (GPT 5.6)** — code review, optimization
- **GLM 5.3 Flash** — documentation, comments

Xem `docs/TASKS.md` để biết task assignment.
