# Known Issues & Unknowns

## Critical Blockers

### Issue 1: No DevEco Studio Installed
**Severity:** Critical | **Status:** Open
**Impact:** Cannot compile, test, or deploy app
**Affected Tasks:** 4.1, 4.3, 4.4, 4.5, 5.2
**Resolution:** Install DevEco Studio NEXT from harmonyos.developer.huawei.com

### Issue 2: Spotify Client ID Not Configured
**Severity:** Critical | **Status:** Open
**Location:** `entry/src/main/ets/services/SpotifyAuthService.ets:24`
**Current Value:** `YOUR_SPOTIFY_CLIENT_ID` (placeholder)
**Resolution:**
1. Create app at developer.spotify.com/dashboard
2. Add redirect URI: `spotube://auth`
3. Copy Client ID → paste into SpotifyAuthService.ets:24

---

## Unverified Components (High Risk)

### Issue 3: Innertube Parser Field Names
**Severity:** High | **Status:** Unverified
**Location:** `entry/src/main/ets/services/YouTubeInnertubeService.ets`
**Risk:** Parser may fail on actual YouTube responses
**Suspect Fields:**
- `contents[].sectionListRenderer` vs `itemSectionRenderer`
- `videoRenderer` vs `compactVideoRenderer` vs `musicResponsiveListItemRenderer`
- `lengthText` location and format
- `streamingData.adaptiveFormats[].url` presence
**Root Cause:** Parser written against documentation, not live responses
**Testing:** Task 4.3

### Issue 4: cryptoFramework API Names
**Severity:** High | **Status:** Unverified
**Location:** `entry/src/main/ets/utils/pkce.ets`
**Suspect APIs:**
- `cryptoFramework.createMd('SHA256')`
- `createRandom().generateRandomSync(length).data`
- `new util.Base64Helper().encodeToStringSync(bytes)`
**Root Cause:** Written against API 12+ docs, actual API 24 may differ
**Testing:** Task 4.4

### Issue 5: AVPlayer State Machine Timing
**Severity:** High | **Status:** Unverified
**Location:** `entry/src/main/ets/services/PlayerService.ets`
**Risk:** `reset()` then immediate `url` assignment may fail
**Root Cause:** `reset()` is async state transition, callback may fire late
**Testing:** Task 4.5
**Possible Fixes:**
- Add delay between `reset()` and `url` assignment
- Wait for `idle` state callback before assigning `url`
- Check if `reset()` returns Promise (await it)

### Issue 6: compatibleSdkVersion Format
**Severity:** Medium | **Status:** Unverified
**Location:** `build-profile.json5:10`
**Current Value:** `"compatibleSdkVersion": "24"`
**Risk:** DevEco may reject bare number, expect marketing string
**Possible Fix:** Change to `"6.0.0(24)"` or format DevEco suggests

### Issue 7: onLoadIntercept Synchronous Constraint
**Severity:** Medium | **Status:** Unverified
**Location:** `entry/src/main/ets/pages/LoginPage.ets:103`
**Risk:** WebView callback must return boolean sync, token exchange is async
**Testing:** Test login flow on device

---

## Known Limitations

### Issue 8: Token Storage Not Encrypted
**Severity:** Low (app sandbox mitigates) | **Status:** TODO
**Location:** `entry/src/main/ets/services/KeystoreService.ets`
**Current:** Tokens stored plaintext in @ohos.data.preferences
**Future Fix:** Phase 8 — HUKS AES-256-GCM encryption

### Issue 9: No Background Playback
**Severity:** Medium | **Status:** Not Implemented
**Missing:**
- `ohos.permission.KEEP_BACKGROUND_RUNNING` in module.json5
- `backgroundModes: ["audioPlayback"]` in abilities[0]
- AVSession implementation in PlayerService
**Future Fix:** Phase 5 — Tasks 5.1, 5.2

### Issue 10: No Pagination
**Severity:** Low | **Status:** Not Implemented
**Current:** Lists load first page only (limit 20-50 items)
**Future Fix:** Phase 7 — Tasks 7.1, 7.2

### Issue 11: No Detail Pages
**Severity:** Low | **Status:** Not Implemented
**Current:** Tap album/artist/playlist queues tracks directly
**Missing:** AlbumPage, ArtistPage, PlaylistPage
**Future Fix:** Phase 6 — Tasks 6.1, 6.2, 6.3

---

## Potential Issues (Not Yet Encountered)

### Issue 12: YouTube ANDROID Client Throttling
**Severity:** Low (speculative) | **Status:** Not Observed
**Risk:** YouTube may throttle or block ANDROID client
**Future Fix:** Add WEB client fallback

### Issue 13: Deep Link Cold Start Delivery
**Severity:** Low | **Status:** Implemented but untested
**Location:** `entry/src/main/ets/entryability/EntryAbility.ets:60`
**Risk:** OS may not deliver `spotube://auth` deep link to cold-started process
**Testing:** Login → background → kill → tap Spotify redirect link

### Issue 14: Playlist Tracks Missing ID (FIXED)
**Status:** Fixed
**Issue:** `getPlaylistTracks(PAGE_SIZE, 0)` missing playlist ID argument

### Issue 15: Nested Vertical Scrolling (FIXED)
**Status:** Fixed
**Issue:** Grid inside Scroll caused gesture conflicts
**Fix:** Replaced Grid with chunked Row layouts

---

## Questions & Unknowns

| # | Question | Status | Resolution |
|---|----------|--------|------------|
| Q1 | Does API 24 have breaking changes from API 12 docs? | Unknown | Compile and test (4.1) |
| Q2 | Can `url` be assigned from any AVPlayer state? | Unknown | Test FSM (4.5) |
| Q3 | How long do googlevideo URLs stay valid? | ~6h assumed | Monitor errors |
| Q4 | Does Innertube return different result types for music? | Unknown | Test searches (4.3) |
| Q5 | Does Spotify rotate refresh tokens on use? | Partially known | Monitor in production |

---

## Security Concerns

### Issue 19: PKCE Verifier Predictability (FIXED)
**Status:** Fixed — replaced Math.random() with cryptoFramework CSPRNG

### Issue 20: Token Exposure in Logs (Potential)
**Severity:** Medium | **Status:** Needs Review
**Risk:** Access tokens may be logged in error messages
**Future Fix:** Add log redaction utility

---

## Performance Concerns

| # | Issue | Severity | Status |
|---|-------|----------|--------|
| 16 | No image caching | Low | Not Implemented |
| 17 | No virtual scrolling (LazyForEach) | Low | Not Implemented |
| 18 | Search debounce (300ms) | Low | Implemented, untested |

---

## Dependency Risks

- **No third-party deps** — all functionality in ArkTS (positive)
- **Spotify API changes** — monitor developer changelog
- **YouTube Innertube changes** — expected, parser will need updates
