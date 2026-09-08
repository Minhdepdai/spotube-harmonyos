# SpotTube HarmonyOS

SpotTube ported to HarmonyOS (API 24), written in ArkTS + ArkUI.  
Streams audio from YouTube without requiring Spotify Premium or Google Play Services.

## Architecture

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for full technical blueprint.

```
┌─────────────────────────────┐
│   ArkUI Pages & Components  │
├─────────────────────────────┤
│   ArkTS Services            │
│   Spotify API │ YT Resolver │
│   AVPlayer    │ Auth/PKCE   │
├─────────────────────────────┤
│   HarmonyOS Platform APIs   │
└─────────────────────────────┘
```

## Requirements

- DevEco Studio 4.0+
- HarmonyOS SDK API 24
- Spotify Developer App (client_id)

## Setup

1. Clone repo
2. Open in DevEco Studio
3. Add `CLIENT_ID` vào `SpotifyAuthService.ets`
4. Build & run on HarmonyOS device/emulator

## Status

- [x] Project structure
- [x] Architecture design
- [x] Spotify OAuth PKCE skeleton
- [x] Spotify API service skeleton
- [x] YouTube Innertube resolver skeleton
- [x] AVPlayer service skeleton
- [ ] UI pages implementation
- [ ] YouTube stream URL parsing
- [ ] Testing on device

## License

GPL-3.0 (same as original SpotTube)
