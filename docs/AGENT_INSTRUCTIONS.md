# Agent Instructions — Remaining Tasks

## What's Done (Phase 1-3 + New)

✅ **Phase 1-3:** Auth, YouTube playback, UI library (HomePage, SearchView, LibraryView, PlayerPage)
✅ **Detail Pages:** AlbumPage, ArtistPage, PlaylistPage (just created)
✅ **Navigation:** HomeView, SearchView, LibraryView now navigate to detail pages
✅ **HuksService:** HUKS encryption service created (needs integration)

---

## Critical Blockers (Must Fix Before Testing)

### 1. Verify cryptoFramework API Names (Task 4.4)
**Priority:** CRITICAL — App will crash if API names wrong

**File:** `entry/src/main/ets/utils/pkce.ets`

**Current code (lines 25, 37, 42):**
```typescript
const md = cryptoFramework.createMd('SHA256');  // ← VERIFY THIS
return cryptoFramework.createRandom().generateRandomSync(length).data;  // ← VERIFY THIS
const base64 = new util.Base64Helper().encodeToStringSync(bytes);  // ← VERIFY THIS
```

**What to do:**
1. Open DevEco Studio → Help → API Reference
2. Search for `cryptoFramework` in `@ohos.security.cryptoFramework`
3. Check if method names are:
   - `createMd` OR `createMessageDigest`?
   - `createRandom` OR `createRand`?
   - `generateRandomSync` OR `generateRandom`?
4. Check if `Base64Helper` is in `@ohos.util` or elsewhere
5. Fix any mismatches in `pkce.ets`

**Test:** Create a simple page that calls `PKCEUtils.generateCodeVerifier()` and logs result.

---

### 2. Test Innertube Parser Field Names (Task 4.3)
**Priority:** HIGH — Parser may fail on real YouTube responses

**File:** `entry/src/main/ets/services/YouTubeInnertubeService.ets`

**What to do:**
1. Add logging to dump raw JSON response:
```typescript
// In searchTracks() around line 80
const response = await req.request(INNERTUBE_BASE + '/search?...', { ... });
const data = JSON.parse(response.result as string);
hilog.info(DOMAIN, TAG, 'Innertube response: %{public}s', JSON.stringify(data, null, 2));
```

2. Run search query "shape of you ed sheeran"
3. Compare actual field names with parser expectations:
   - `contents[0].twoColumnSearchResultsRenderer` — does this exist?
   - `primaryContents.sectionListRenderer.contents` — correct path?
   - `videoRenderer.videoId` — is videoId at this level?
   - `lengthText.simpleText` — duration field name?
   - `title.runs[0].text` — title structure?

4. Fix any field name mismatches
5. Remove debug logging

**Expected failures:**
- YouTube changes field names every few months
- Parser may need updates for current API version

---

### 3. Verify AVPlayer State Machine (Task 4.5)
**Priority:** HIGH — Race condition possible

**File:** `entry/src/main/ets/services/PlayerService.ets`

**Current code (lines 100-110):**
```typescript
case 'idle':
  if (next === PlayerState.LOADING) {
    // AVPlayer requires reset() before setting url
    this.avPlayer.reset();  // ← Does this complete synchronously?
    this.avPlayer.url = track.streamUrl;  // ← Can we assign immediately?
  }
```

**What to do:**
1. Add timing logs:
```typescript
hilog.info(DOMAIN, TAG, 'Calling reset()');
await this.avPlayer.reset();  // Make it async
hilog.info(DOMAIN, TAG, 'Reset complete, setting url');
this.avPlayer.url = track.streamUrl;
hilog.info(DOMAIN, TAG, 'URL set, waiting for stateChange');
```

2. Test track switching:
   - Play track A
   - Tap track B immediately
   - Does it crash? Does audio play?

3. If race condition exists:
   - Add `await this.avPlayer.reset()` (make it async)
   - OR wait for `stateChange` to 'idle' before setting url

**Test cases:**
- Play first track (cold start)
- Switch tracks rapidly (5x in 2 seconds)
- Seek while switching
- Pause/resume during track change

---

### 4. Fix compatibleSdkVersion (Task 4.1)
**Priority:** MEDIUM — DevEco may reject "24"

**File:** `build-profile.json5` (line 10)

**Current:**
```json5
"compatibleSdkVersion": "24",
"targetSdkVersion": "24",
```

**What to do:**
1. Open project in DevEco Studio
2. If build fails with SDK version error, change to:
```json5
"compatibleSdkVersion": "6.0.0(24)",
"targetSdkVersion": "6.0.0(24)",
```

3. DevEco will show exact format it expects

---

## Security Hardening (Optional but Recommended)

### 5. Integrate HUKS Encryption (Task 8.2)
**Priority:** MEDIUM — Tokens currently stored plaintext

**Files:**
- `entry/src/main/ets/services/HuksService.ets` (created)
- `entry/src/main/ets/services/KeystoreService.ets` (needs update)
- `entry/src/main/ets/entryability/EntryAbility.ets` (needs init)

**What to do:**

1. **Init HuksService in EntryAbility.onCreate:**
```typescript
// entry/src/main/ets/entryability/EntryAbility.ets
import { HuksService } from '../services/HuksService';

async onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): Promise<void> {
  await KeystoreService.getInstance().init(this.context);
  await CacheService.getInstance().init(this.context);
  
  // Add this:
  try {
    await HuksService.getInstance().init();
  } catch (err) {
    hilog.error(DOMAIN, TAG, 'HUKS init failed (continuing without encryption): %{public}s', err.message);
  }
  
  this.captureAuthCallback(want);
}
```

2. **Update KeystoreService to encrypt tokens:**
```typescript
// entry/src/main/ets/services/KeystoreService.ets
import { HuksService } from './HuksService';

// Add private field:
private huks = HuksService.getInstance();

// Update saveTokens():
async saveTokens(accessToken: string, refreshToken: string, expiresAt: number): Promise<void> {
  try {
    const encrypted = await this.huks.encrypt(JSON.stringify({ accessToken, refreshToken }));
    await this.write(K_ENCRYPTED_TOKENS, encrypted);
  } catch (err) {
    // Fallback to plaintext if HUKS fails
    hilog.warn(DOMAIN, TAG, 'Encryption failed, storing plaintext: %{public}s', err.message);
    await this.write(K_ACCESS_TOKEN, accessToken);
    await this.write(K_REFRESH_TOKEN, refreshToken);
  }
  await this.write(K_EXPIRES_AT, expiresAt.toString());
}

// Update init() to try decryption:
async init(context: Context): Promise<void> {
  this.store = await preferences.getPreferences(context, STORE_NAME);
  
  const encrypted = await this.store.get(K_ENCRYPTED_TOKENS, '') as string;
  if (encrypted) {
    try {
      const decrypted = await this.huks.decrypt(encrypted);
      const tokens = JSON.parse(decrypted) as { accessToken: string; refreshToken: string };
      this.memory[K_ACCESS_TOKEN] = tokens.accessToken;
      this.memory[K_REFRESH_TOKEN] = tokens.refreshToken;
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'Decryption failed, trying plaintext: %{public}s', err.message);
      this.memory[K_ACCESS_TOKEN] = await this.store.get(K_ACCESS_TOKEN, '') as string;
      this.memory[K_REFRESH_TOKEN] = await this.store.get(K_REFRESH_TOKEN, '') as string;
    }
  } else {
    this.memory[K_ACCESS_TOKEN] = await this.store.get(K_ACCESS_TOKEN, '') as string;
    this.memory[K_REFRESH_TOKEN] = await this.store.get(K_REFRESH_TOKEN, '') as string;
  }
  
  this.memory[K_EXPIRES_AT] = await this.store.get(K_EXPIRES_AT, '0') as string;
  // ... rest of init
}
```

3. **Add K_ENCRYPTED_TOKENS constant:**
```typescript
const K_ENCRYPTED_TOKENS = 'encrypted_tokens';
```

4. **Test:**
- Login fresh
- Check preferences.db → tokens should be encrypted
- Logout → login again → should work

---

## Remaining Features (Nice to Have)

### 6. Background Playback (Task 5.2)
**Priority:** LOW — App works without it

**What's needed:**
- AVSession integration (controls in notification center)
- `ohos.permission.KEEP_BACKGROUND_RUNNING` in module.json5
- `backgroundModes: ["audioPlayback"]` in ability config
- `startBackgroundRunning()` when playback starts
- `stopBackgroundRunning()` when stopped

**Reference:** HarmonyOS AVSession Kit documentation

---

### 7. Pagination Support (Task 7.1)
**Priority:** LOW — Most lists load 50 items, enough for testing

**What's needed:**
- SpotifyApiService already has `limit`/`offset` params
- Add `getNext()` helper to parse `next` URL from PagingObject
- Infinite scroll in views (use `onReachEnd()` callback)

**Example:**
```typescript
async getNext<T>(paging: PagingObject<T>): Promise<PagingObject<T> | null> {
  if (!paging.next) return null;
  // Parse URL path and query params
  const url = new URL(paging.next);
  const path = url.pathname.replace('/v1', '');
  return this.get(path + url.search);
}
```

---

### 8. LazyForEach for Large Lists (Task 7.2)
**Priority:** LOW — ForEach works fine for <100 items

**What's needed:**
- Implement `IDataSource` interface for track lists
- Replace `ForEach` with `LazyForEach` in SearchView, LibraryView
- Add `cachedCount(5)` to List for smooth scrolling

**Reference:** HarmonyOS ArkUI LazyForEach documentation

---

## Testing Checklist

### Smoke Test (Minimum Viable)
- [ ] Login with Spotify (OAuth PKCE flow)
- [ ] Search "shape of you" → see results
- [ ] Tap track → audio plays
- [ ] Switch tabs (Home/Search/Library) → state preserved
- [ ] Tap album → AlbumPage loads
- [ ] Tap artist → ArtistPage loads
- [ ] Tap playlist → PlaylistPage loads
- [ ] Play track → PlayerPage shows controls
- [ ] Pause/resume works
- [ ] Seek forward/backward works
- [ ] Next/previous track works
- [ ] Shuffle on/off works
- [ ] Repeat off/one/all works

### Edge Cases
- [ ] Rapid track switching (no crash)
- [ ] Network loss during playback (graceful error)
- [ ] Invalid Spotify Client ID (shows setup guidance)
- [ ] YouTube returns no results (shows "No matches")
- [ ] Stream URL expires mid-playback (auto-retry with fresh URL)
- [ ] App backgrounded during playback (audio continues or stops gracefully)

---

## Known Issues to Watch For

1. **Token refresh race** — If multiple API calls hit 401 simultaneously, refresh token called multiple times
   - **Fix:** Add mutex/lock in `SpotifyAuthService.ensureAccessToken()`

2. **Memory leak in listeners** — PlayerService listeners not unsubscribed in `aboutToDisappear()`
   - **Fix:** Call `unsubs.forEach(fn => fn())` in all components

3. **Image loading** — No caching, re-downloads on scroll
   - **Fix:** Add `ohpm install @ohos/imageknife` for image caching

4. **Search debounce** — 350ms may feel slow
   - **Fix:** Reduce to 200ms if needed

---

## File Structure Summary

```
entry/src/main/ets/
├── entryability/EntryAbility.ets  (needs HUKS init)
├── pages/
│   ├── SplashPage.ets             (done)
│   ├── LoginPage.ets              (done)
│   ├── HomePage.ets               (done)
│   ├── PlayerPage.ets             (done)
│   ├── AlbumPage.ets              (NEW - done)
│   ├── ArtistPage.ets             (NEW - done)
│   └── PlaylistPage.ets           (NEW - done)
├── views/
│   ├── HomeView.ets               (updated - navigates to detail pages)
│   ├── SearchView.ets             (updated - navigates to detail pages)
│   └── LibraryView.ets            (updated - navigates to detail pages)
├── services/
│   ├── SpotifyAuthService.ets     (needs CLIENT_ID config)
│   ├── SpotifyApiService.ets      (done, has pagination support)
│   ├── YouTubeInnertubeService.ets (needs field name verification)
│   ├── TrackResolver.ets          (done)
│   ├── PlayerService.ets          (needs AVPlayer state verification)
│   ├── CacheService.ets           (done)
│   ├── KeystoreService.ets        (needs HUKS integration)
│   └── HuksService.ets            (NEW - needs integration)
├── components/                    (all done)
├── models/                        (done)
└── utils/
    ├── pkce.ets                   (needs API name verification)
    ├── query.ets                  (done)
    └── duration.ets               (done)
```

---

## Next Steps Priority

1. **Install DevEco Studio** (blocker for all testing)
2. **Verify cryptoFramework API names** (Task 4.4 - CRITICAL)
3. **Test Innertube parser** (Task 4.3 - HIGH)
4. **Verify AVPlayer state machine** (Task 4.5 - HIGH)
5. **Fix compatibleSdkVersion** (Task 4.1 - MEDIUM)
6. **Integrate HUKS encryption** (Task 8.2 - MEDIUM)
7. **Background playback** (Task 5.2 - LOW)
8. **LazyForEach optimization** (Task 7.2 - LOW)

---

## Questions for User

1. **Spotify Client ID** — Have you registered app at developer.spotify.com/dashboard?
2. **DevEco Studio** — Installed yet? Which version?
3. **Test device** — HarmonyOS phone/tablet available, or emulator only?

---

## Agent-Specific Instructions

### For Luna (Codex GPT 5.6) — Code Review
```
REVIEW: All new detail pages (AlbumPage, ArtistPage, PlaylistPage)
CHECK: 
- ArkTS strict-mode compliance (no any, proper types)
- Memory leaks (listener cleanup in aboutToDisappear)
- Error handling (all async calls wrapped in try/catch)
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

---

## Notes

- **No DevEco Studio** — All code written without compilation. Expect ArkTS strict-mode errors.
- **No third-party deps** — Everything in pure ArkTS (positive for now)
- **Dark theme** — All pages use dark colors from `resources/base/element/color.json`
- **Spotify accent** — `#1DB954` (spotube_green)
- **YouTube client** — ANDROID (bypasses signature cipher)

Good luck! 🚀
