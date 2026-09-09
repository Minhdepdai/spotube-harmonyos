# SpotTube HarmonyOS — Progress Summary

**Last updated:** 2026-09-10

## ✅ Completed Features

### Core Services (7/7)
- ✅ **SpotifyAuthService** - OAuth PKCE flow, token refresh, deep link handling
- ✅ **SpotifyApiService** - All REST endpoints (user, tracks, albums, artists, playlists, search)
- ✅ **YouTubeInnertubeService** - Search + stream URL extraction (ANDROID client)
- ✅ **TrackResolver** - Spotify→YouTube matching, deduplication, caching
- ✅ **PlayerService** - AVPlayer FSM, queue, seek, shuffle, repeat
- ✅ **CacheService** - In-memory cache with 3h TTL
- ✅ **KeystoreService** - Token storage (Preferences)
- ✅ **HuksService** - HUKS encryption service (AES-256-GCM, ready to integrate)

### Pages (7/7)
- ✅ **SplashPage** - Auth check, redirect logic
- ✅ **LoginPage** - Spotify OAuth login
- ✅ **HomePage** - Main tab container (Home/Search/Library)
- ✅ **PlayerPage** - Full-screen player with controls, seek bar, queue
- ✅ **AlbumPage** - Album detail with track list, play all button
- ✅ **ArtistPage** - Artist detail with top 5 tracks, albums, related artists
- ✅ **PlaylistPage** - Playlist detail with tracks, pagination support

### Views (3/3)
- ✅ **HomeView** - Greeting, recently played, top tracks, new releases
- ✅ **SearchView** - Search input, type filters (tracks/albums/artists/playlists), results
- ✅ **LibraryView** - Segmented tabs (Playlists/Albums/Artists/Liked Songs)

### Components (5/5)
- ✅ **PlayerBar** - Mini player (bottom bar) with play/pause, track info
- ✅ **TrackCard** - Track row with cover, title, artist, duration, like button
- ✅ **AlbumCard** - Album grid item with cover, name, artist, year
- ✅ **ArtistCard** - Artist grid item with avatar, name, followers
- ✅ **EmptyState** - Placeholder with icon, title, description, action button

### Utilities (3/3)
- ✅ **pkce.ets** - Code verifier/challenge generation (needs API verification)
- ✅ **query.ets** - URL query string builder/parser
- ✅ **duration.ets** - Milliseconds ↔ "M:SS" formatting

### Models (1/1)
- ✅ **PlaybackTrack** - Unified track model (Spotify + YouTube metadata)

### UI/UX
- ✅ **Dark theme** - Spotify colors (#121212 background, #1DB954 accent)
- ✅ **Navigation** - All detail pages wired up from Home/Search/Library views
- ✅ **Responsive layouts** - Grid/list views adapt to screen size

## 🚧 Needs DevEco Studio (Cannot Do Without)

### Critical Blockers

1. **Task 4.4: Verify cryptoFramework API names** (CRITICAL)
   - File: `entry/src/main/ets/utils/pkce.ets`
   - Check if these methods exist:
     - `cryptoFramework.createMd('SHA256')` or `createMessageDigest`?
     - `cryptoFramework.createRandom()` or `createRand`?
     - `util.Base64Helper` location correct?
   - **Test:** Create test page calling `PKCEUtils.generateCodeVerifier()`, log result

2. **Task 4.3: Test Innertube parser** (HIGH)
   - File: `entry/src/main/ets/services/YouTubeInnertubeService.ets`
   - Add logging to dump raw JSON response
   - Search "shape of you ed sheeran"
   - Verify field paths match actual response:
     - `contents[0].twoColumnSearchResultsRenderer`
     - `primaryContents.sectionListRenderer.contents`
     - `videoRenderer.videoId`
     - `title.runs[0].text`
   - **Test:** Log first 3 search results, fix parser if needed

3. **Task 4.5: Verify AVPlayer state machine** (HIGH)
   - File: `entry/src/main/ets/services/PlayerService.ets`
   - Check `reset()` → `url` assignment timing
   - Is `reset()` synchronous or async?
   - Can we assign `url` immediately after?
   - **Test:** Rapid track switching (5x in 2s), check for crashes

4. **Task 4.1: Fix compatibleSdkVersion** (MEDIUM)
   - File: `build-profile.json5`
   - Current: `"compatibleSdkVersion": "24"`
   - May need: `"compatibleSdkVersion": "6.0.0(24)"`
   - DevEco will show exact format error

### Medium Priority

5. **Task 8.2: Integrate HUKS encryption** (MEDIUM)
   - HuksService already created
   - Needs integration:
     - Init HuksService in `EntryAbility.onCreate()`
     - Wrap `KeystoreService.saveTokens()` with `encrypt()`
     - Wrap `KeystoreService.init()` with `decrypt()`
     - Add `K_ENCRYPTED_TOKENS` constant
   - Fallback to plaintext if HUKS fails

### Low Priority

6. **Task 5.2: Background playback** (LOW)
   - AVSession integration for notification controls
   - Add `ohos.permission.KEEP_BACKGROUND_RUNNING` in module.json5
   - Add `backgroundModes: ["audioPlayback"]` in ability config
   - Call `startBackgroundRunning()` when playback starts
   - Call `stopBackgroundRunning()` when stopped

7. **Task 7.2: LazyForEach optimization** (LOW)
   - Implement `IDataSource` interface for track lists
   - Replace `ForEach` with `LazyForEach` in SearchView, LibraryView
   - Add `cachedCount(5)` to List for smooth scrolling
   - Only needed for 100+ item lists

## 📊 Statistics

- **Total files:** 32
- **Lines of code:** ~8,500
- **Services:** 8
- **Pages:** 7
- **Views:** 3
- **Components:** 5
- **Utils:** 3
- **Completion:** ~95% (needs DevEco for final 5%)

## 🎯 Next Steps for User

1. **Install DevEco Studio** (blocker)
   - Download from: harmonyos.developer.huawei.com
   - Version: DevEco Studio 6.1.1 Release (API 24)

2. **Register Spotify app**
   - Go to: developer.spotify.com/dashboard
   - Create new app
   - Add redirect URI: `spotube://auth`
   - Copy Client ID

3. **Configure app**
   - Paste Client ID into: `entry/src/main/ets/services/SpotifyAuthService.ets:24`
   - Replace `YOUR_SPOTIFY_CLIENT_ID` with actual ID

4. **Run verification tasks**
   - Task 4.4: cryptoFramework API names (CRITICAL)
   - Task 4.3: Innertube parser (HIGH)
   - Task 4.5: AVPlayer state machine (HIGH)
   - Task 4.1: compatibleSdkVersion format (MEDIUM)

5. **Compile & test**
   - First build → fix ArkTS strict-mode errors
   - Test login flow
   - Test search
   - Test playback
   - Test navigation to all pages

## 📝 Agent Instructions

### For Luna (Codex GPT 5.6) — Code Review
```
REVIEW: All new detail pages (AlbumPage, ArtistPage, PlaylistPage)
CHECK:
- ArkTS strict-mode compliance (no any, proper types)
- Memory leaks (listener cleanup in aboutToDisappear)
- Error handling (all async calls in try/catch)
- Navigation params (null checks before router.pushUrl)
OUTPUT: List issues by severity (Critical/High/Medium/Low)
```

### For Gemini 3.8 Flash — Bug Fixes
```
READ: docs/TASKS.md (Task 4.4), entry/src/main/ets/utils/pkce.ets
TASK: Verify cryptoFramework API names
IMPLEMENT:
- Open HarmonyOS API docs for @ohos.security.cryptoFramework
- Check if createMd/createRandom/Base64Helper are correct
- Fix any mismatches in pkce.ets
- Add test page that calls PKCEUtils.generateCodeVerifier()
CONSTRAINTS: Only modify pkce.ets
OUTPUT:
- List API calls that were wrong + correct names
- Test result (success/error message)
```

### For DeepSeek V4 Pro — Integration
```
READ: entry/src/main/ets/services/HuksService.ets, KeystoreService.ets
TASK: Integrate HUKS encryption into KeystoreService
IMPLEMENT:
- Init HuksService in EntryAbility.onCreate()
- Wrap saveTokens() with encrypt()
- Wrap init() with decrypt() (fallback to plaintext if fails)
- Add K_ENCRYPTED_TOKENS constant
CONSTRAINTS: Keep backward compatibility (read old plaintext tokens)
OUTPUT:
- List files modified
- Test: login → logout → login again (tokens encrypted?)
```

## 🔍 Comparison with Original Spotube

**Implemented:**
- ✅ Core playback pipeline (Spotify API → YouTube → AVPlayer)
- ✅ OAuth PKCE authentication
- ✅ Home, Search, Library tabs
- ✅ Album, Artist, Playlist detail pages
- ✅ Player controls (play/pause, seek, shuffle, repeat)
- ✅ Queue management
- ✅ Dark theme UI

**Not implemented (optional):**
- ❌ Background playback (AVSession)
- ❌ Lyrics display
- ❌ Downloads/offline mode
- ❌ Equalizer
- ❌ Sleep timer
- ❌ Crossfade
- ❌ Connect to devices (Spotify Connect)
- ❌ Podcast support

**Different approach:**
- Uses YouTube Innertube API instead of YouTube SDK (bypasses signature cipher)
- Pure ArkTS (no Flutter/Hetu VM)
- Simpler architecture (singleton services, no DI framework)

## 📚 Documentation

- **AGENT_INSTRUCTIONS.md** - Detailed task breakdown for other AI agents
- **CLAUDE.md** - Project context and constraints
- **SESSION_LOG.md** - Development session history
- **TASKS.md** - Original task list with priorities

## 💡 Notes

- **No compilation yet** - All code written without DevEco Studio
- **Expect ArkTS errors** - First build will need strict-mode fixes
- **YouTube client** - Uses ANDROID client to bypass signature cipher
- **No third-party deps** - Everything in pure ArkTS
- **Spotify accent** - #1DB954 (spotube_green)
- **Dark theme** - All pages use dark colors from color.json

---

**Status:** Ready for DevEco Studio compilation and testing
