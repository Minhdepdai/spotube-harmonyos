# Task Assignment — Multi-Agent Workflow

## Agent Capabilities

| Agent | Model | Strength | Use For |
|-------|-------|----------|---------|
| Claude Code (Opus 5) | claude-opus-5 | Architecture, debugging, complex logic | Critical bugs, design decisions, integration issues |
| Claude Code (Sonnet) | claude-sonnet-5 | Balanced speed/quality | General coding, refactoring, medium complexity |
| OpenCode (DeepSeek V4 Pro) | deepseek-v4-pro | Fast code generation | Boilerplate, straightforward implementations |
| OpenCode (DeepSeek Flash) | deepseek-flash | Very fast iteration | Quick fixes, small changes, exploration |
| OpenCode (Gemini 3.8 Flash) | gemini-3.8-flash | Fast, good at patterns | UI components, repetitive code |
| OpenCode (Claude Sonnet 4.6) | claude-sonnet-4.6 | Balanced | Backup for Claude Code tasks |
| Codex (GPT 5.6 Luna High) | gpt-5.6-luna | Code review, optimization | Performance tuning, code quality |
| Z.AI (GLM 5.3 Flash) | glm-5.3-flash | Documentation, comments | README, docstrings, comments |

## Phase 4 — Compile & Verify

### Task 4.1: DevEco Setup & First Compile
**Agent:** Claude Code (Opus 5)
**Estimated:** 2-4 hours
- Install DevEco Studio NEXT
- Open project, sync SDK API 24
- If compatibleSdkVersion: "24" rejected, change to "6.0.0(24)"
- Build, collect ArkTS strict-mode errors
- Fix errors one by one

### Task 4.2: Spotify Client ID Setup
**Agent:** Any (simple)
**Estimated:** 5 minutes
- Register app at developer.spotify.com/dashboard
- Add redirect URI: spotube://auth
- Copy Client ID
- Replace YOUR_SPOTIFY_CLIENT_ID at SpotifyAuthService.ets:24

### Task 4.3: Test Innertube Parser
**Agent:** Claude Code (Opus 5)
**Estimated:** 1-2 hours
- Deploy app to emulator/device
- Login with Spotify
- Search for a track
- Add hilog.info() to dump raw JSON response
- Compare with parser field names
- Fix field names based on actual response

### Task 4.4: Verify cryptoFramework API
**Agent:** Claude Code (Sonnet)
**Estimated:** 30-60 minutes
- Test PKCE flow during login
- If createMd fails, check API docs for correct method name
- If createRandom fails, verify signature
- If Base64Helper fails, check @ohos.util imports
- Fix API calls based on actual HarmonyOS API 24 surface

### Task 4.5: Test AVPlayer State Machine
**Agent:** Claude Code (Opus 5)
**Estimated:** 1-2 hours
- Play a track, observe state transitions
- Check if reset() then immediate url assignment works
- If fails, add delay or wait for idle state callback
- Test queue navigation (next/prev)
- Test shuffle/repeat modes

## Phase 5 — Background Playback

### Task 5.1: Add Permissions
**Agent:** Claude Code (Sonnet)
**Estimated:** 5 minutes
- Add ohos.permission.KEEP_BACKGROUND_RUNNING to module.json5
- Add backgroundModes: ["audioPlayback"] to abilities[0]

### Task 5.2: Implement AVSession
**Agent:** Claude Code (Opus 5)
**Estimated:** 2-3 hours
- Import avSession from @ohos.multimedia.avSession
- Create and activate AVSession in PlayerService
- Set metadata on track change
- Set playback state on state change
- Handle notification controls (play/pause/next/prev)
- Call startBackgroundRunning() in onBackground()

## Phase 6 — Detail Pages

### Task 6.1: Album Page
**Agent:** OpenCode (DeepSeek V4 Pro)
**Estimated:** 1-2 hours
- Create AlbumPage.ets with route param albumId
- Call SpotifyApiService.getAlbum(albumId)
- Display album info + track list
- Play All button queues all tracks

### Task 6.2: Artist Page
**Agent:** OpenCode (Gemini 3.8 Flash)
**Estimated:** 1-2 hours
- Create ArtistPage.ets with route param artistId
- Call getArtist(), getArtistAlbums(), getArtistTopTracks()
- Display artist info, top tracks, albums grid

### Task 6.3: Playlist Page
**Agent:** OpenCode (DeepSeek V4 Pro)
**Estimated:** 1-2 hours
- Create PlaylistPage.ets with route param playlistId
- Call getPlaylist(), getPlaylistTracks(playlistId, limit, offset)
- Display playlist info + track list

## Phase 7 — Pagination

### Task 7.1: SpotifyApiService Pagination Support
**Agent:** OpenCode (DeepSeek Flash)
**Estimated:** 30 minutes
- Add getNext(url) method
- Add getPage(path, offset, limit) method

### Task 7.2: UI Infinite Scroll
**Agent:** OpenCode (Gemini 3.8 Flash)
**Estimated:** 2-3 hours
- Add loadingMore state to views
- Use onReachEnd() callback on List/Scroll
- Check if pagingObject.next exists, call getNext()
- Append results to existing array

### Task 7.3: Code Review
**Agent:** Codex (GPT 5.6 Luna High)
**Estimated:** 30 minutes
- Review pagination implementation
- Check for memory leaks
- Verify error handling
- Suggest optimizations

## Phase 8 — HUKS Token Encryption

### Task 8.1: HUKS Key Generation
**Agent:** Claude Code (Opus 5)
**Estimated:** 1 hour
- Import huks from @ohos.security.huks
- Generate persistent key alias on first run
- Store key alias in Preferences

### Task 8.2: Encrypt/Decrypt Functions
**Agent:** Claude Code (Opus 5)
**Estimated:** 1-2 hours
- Implement encrypt(plaintext) using HUKS AES-256-GCM
- Implement decrypt(ciphertext)
- Store IV with encrypted data

### Task 8.3: Migration Logic
**Agent:** Claude Code (Sonnet)
**Estimated:** 30 minutes
- On init, check if stored token is plaintext
- If plaintext, encrypt and rewrite
- Log migration success

## Ongoing — Documentation

### Task: Add Docstrings & Comments
**Agent:** Z.AI (GLM 5.3 Flash)
**Estimated:** 2-3 hours
- Add JSDoc-style comments to all public methods
- Document complex logic blocks
- Add inline comments for non-obvious decisions
- Update README.md with setup instructions

## Shared Memory Files

All agents read/write these files to coordinate:
- docs/DECISIONS.md — architectural decisions + rationale
- docs/PROGRESS.md — what is done, what is next
- docs/ISSUES.md — bugs, blockers, unknowns
- CLAUDE.md — technical context

Before starting a task, check docs/PROGRESS.md for dependencies.
After completing a task, update docs/PROGRESS.md with results.
