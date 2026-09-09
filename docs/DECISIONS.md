# Architectural Decisions

## Decision 1: Option A — Native ArkTS (No Hetu VM)
**Date:** 2026-09-09
**Status:** Final
**Context:** SpotTube v5 uses Hetu Script VM to run plugin bytecode (spotube_plugin.out). Porting a Dart-implemented VM to ArkTS to run someone else's bytecode is a large, thankless project.
**Decision:** Drop the plugin layer entirely. Implement Spotify Web API, OAuth PKCE flow, and YouTube resolution directly in ArkTS.
**Trade-offs:**
- ✅ Whole audio path is readable, debuggable, no VM overhead
- ❌ Cannot load third-party metadata plugins
**Alternatives considered:**
- Bridge module with embedded Dart runtime (rejected: too complex)
- Rewrite Hetu VM in ArkTS (rejected: 10x effort, maintenance burden)

## Decision 2: YouTube Innertube API (No SDK)
**Date:** 2026-09-09
**Status:** Final
**Context:** HarmonyOS has no Google Play Services, no YouTube SDK. SpotTube upstream ships 3 backends (youtube_explode_dart, NewPipe, yt-dlp) — none portable to HarmonyOS.
**Decision:** Talk to Innertube API directly over HTTP. Use ANDROID client context to bypass signature cipher.
**Trade-offs:**
- ✅ No API key registration required
- ✅ Stream URLs usable directly (no JS signature solving)
- ❌ YouTube changes field names regularly (parser fragility)
- ❌ YouTube may throttle ANDROID client (no fallback yet)
**Technical detail:**
```typescript
clientName: 'ANDROID'
clientVersion: '19.09.37'
androidSdkVersion: 30
```
Returns direct googlevideo URLs without signatureCipher field.

## Decision 3: Audio Format Preference
**Date:** 2026-09-09
**Status:** Final
**Context:** YouTube returns multiple audio formats per video. Need to pick best quality vs decoder support.
**Decision:** Prefer itags in order: 251 (opus 160k), 140 (m4a 128k), 250 (opus 70k), 249 (opus 50k). Fall back to highest-bitrate audio with URL.
**Trade-offs:**
- ✅ Opus 160k is best quality
- ✅ M4A/AAC has widest decoder support
- ❌ Opus may not play on very old HarmonyOS versions

## Decision 4: Track Matching Algorithm
**Date:** 2026-09-09
**Status:** Final
**Context:** Need to match Spotify track metadata to YouTube video.
**Decision:**
1. Search query: `{track name} {artist name} audio`
2. Prefer channels ending in `- Topic` (YouTube auto-generated music channel)
3. Require video duration within 10 seconds of Spotify track duration
**Trade-offs:**
- ✅ `- Topic` channels usually have exact master recording
- ✅ Duration filter removes covers/remixes
- ❌ May miss tracks not in YouTube Music catalog

## Decision 5: OAuth PKCE (No Client Secret)
**Date:** 2026-09-09
**Status:** Final
**Context:** Mobile app cannot keep client secret. PKCE binds authorization code to per-request verifier.
**Decision:** Use OAuth PKCE flow with Spotify.
**Trade-offs:**
- ✅ No client secret in app binary
- ✅ Industry standard for mobile apps
- ❌ Requires user interaction (browser redirect)
**Implementation:**
- Verifier: 64 bytes from cryptoFramework CSPRNG
- Challenge: SHA256(verifier), base64url-encoded
- State: 16 bytes random, base64url-encoded
- Both persisted to survive cold start

## Decision 6: Singleton Services (No DI)
**Date:** 2026-09-09
**Status:** Final
**Context:** Need shared state across UI (player, auth, cache).
**Decision:** Use singleton pattern with `getInstance()` for all services.
**Trade-offs:**
- ✅ Simple, no framework overhead
- ✅ Easy to access from any component
- ❌ Hard to mock in tests (but no tests yet)
- ❌ Global state can cause coupling
**Alternatives considered:**
- Dependency injection framework (rejected: overkill for current scale)
- AppStorage for all state (rejected: too granular, hard to manage)

## Decision 7: Token Storage (Preferences, Not HUKS)
**Date:** 2026-09-09
**Status:** Temporary (TODO: HUKS)
**Context:** Need to persist OAuth tokens across app restarts.
**Decision:** Store tokens in @ohos.data.preferences (plaintext).
**Trade-offs:**
- ✅ Simple, synchronous reads
- ✅ App sandbox provides basic protection
- ❌ Root device can read tokens
- ❌ Not encrypted at rest
**Future work:** Phase 8 will add HUKS AES-256-GCM encryption.

## Decision 8: In-Memory Mirror for Preferences
**Date:** 2026-09-09
**Status:** Final
**Context:** UI needs synchronous `isAuthenticated()` checks, but Preferences is async.
**Decision:** Load all Preferences into memory on init. Writes go to both memory and disk.
**Trade-offs:**
- ✅ Synchronous reads in UI
- ✅ Fast state checks
- ❌ Memory overhead (minimal — only 5 small strings)

## Decision 9: WebView OAuth (Not Custom Tab)
**Date:** 2026-09-09
**Status:** Final
**Context:** Need to intercept `spotube://auth` callback after Spotify authorization.
**Decision:** Use in-app WebView component with `onLoadIntercept` callback.
**Trade-offs:**
- ✅ Can intercept custom scheme redirect
- ✅ No external browser needed
- ❌ WebView may lack some browser features (cookies, autofill)
**Alternative:** OS deep-link delivery (also implemented as fallback for cold start)

## Decision 10: Cache Stream URLs (3h TTL)
**Date:** 2026-09-09
**Status:** Final
**Context:** YouTube stream URLs expire after ~6 hours. Resolution costs 2 HTTP round-trips.
**Decision:** Cache resolved stream URLs for 3 hours. Invalidate on playback error.
**Trade-offs:**
- ✅ Avoids redundant lookups
- ✅ 3h is safe margin before 6h expiry
- ❌ Stale cache if YouTube revokes early (mitigated by revalidate logic)

## Decision 11: Dedupe In-Flight Lookups
**Date:** 2026-09-09
**Status:** Final
**Context:** Queue prefetch and user tap can race, causing duplicate YouTube lookups.
**Decision:** Track in-flight lookups in Map. Return same promise for duplicate requests.
**Trade-offs:**
- ✅ No wasted HTTP requests
- ✅ Consistent results
- ❌ Slight complexity in TrackResolver

## Decision 12: AVPlayer State Machine
**Date:** 2026-09-09
**Status:** Final (needs testing)
**Context:** AVPlayer is driven by state callbacks, not linear await chain.
**Decision:** Use stateChange callback to drive state transitions:
- `idle` → assign `url` → `initialized`
- `initialized` → call `prepare()` → `prepared`
- `prepared` → call `play()` → `playing`
**Trade-offs:**
- ✅ Matches AVPlayer's actual API
- ❌ Complex state management
- ❌ Timing issues possible (reset() → url assignment)

## Decision 13: Query Building Without URL API
**Date:** 2026-09-09
**Status:** Final
**Context:** ArkTS does not expose URL/URLSearchParams as globals. @ohos.url has different API shape.
**Decision:** Custom `buildQuery()` and `parseQuery()` using `encodeURIComponent` (standard ECMAScript).
**Trade-offs:**
- ✅ Always available
- ✅ Handles custom schemes (spotube://auth)
- ❌ Manual implementation (but simple)

## Decision 14: Search/Library as Tab Views (Not Routes)
**Date:** 2026-09-09
**Status:** Final
**Context:** Original scaffold had SearchPage and LibraryPage as standalone routes.
**Decision:** Make them tab views inside HomePage to keep state alive across tab switches.
**Trade-offs:**
- ✅ State preserved when switching tabs
- ✅ Faster tab switching (no re-render)
- ❌ All views in memory at once (but small footprint)
