# SpotTube HarmonyOS

A native HarmonyOS port of [SpotTube](https://github.com/KRTirtho/spotube) — Spotify metadata,
YouTube audio. No Spotify Premium, no Google Play Services, no Flutter.

Written in **ArkTS + ArkUI** for HarmonyOS API 24.

## How it works

Spotify's Web API returns track metadata but no playable audio for free accounts.
Every track is therefore matched against YouTube by name, artist and duration, and
the audio is streamed from there.

```
Spotify Web API ──► track metadata ──┐
                                     ├──► match by title/artist/duration ──► googlevideo URL ──► AVPlayer
YouTube Innertube ─► audio streams ──┘
        (ANDROID client — no API key registration, no signature solving)
```

## Architecture

```
┌──────────────────────────────────────────────┐
│  pages/      SplashPage · LoginPage          │
│              HomePage (tabs) · PlayerPage     │
├──────────────────────────────────────────────┤
│  views/      HomeView · SearchView · LibraryView │
│  components/ TrackCard · PlayerBar · AlbumCard   │
│              ArtistCard · EmptyState             │
├──────────────────────────────────────────────┤
│  services/   SpotifyAuthService  (OAuth PKCE) │
│              SpotifyApiService   (REST)       │
│              YouTubeInnertubeService          │
│              TrackResolver  (cache + match)   │
│              PlayerService  (queue + AVPlayer)│
│              CacheService · KeystoreService   │
├──────────────────────────────────────────────┤
│  utils/      pkce · query · duration          │
├──────────────────────────────────────────────┤
│  HarmonyOS   @ohos.net.http  @ohos.multimedia │
│              @ohos.data.preferences           │
│              @ohos.security.cryptoFramework   │
│              @ohos.web.webview                │
└──────────────────────────────────────────────┘
```

Full blueprint: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
Build history and decisions: [docs/SESSION_LOG.md](docs/SESSION_LOG.md)

## Requirements

- DevEco Studio with the HarmonyOS API 24 SDK
- A Spotify Developer app (free)
- A HarmonyOS phone/tablet or emulator

## Setup

1. **Register a Spotify app** at <https://developer.spotify.com/dashboard>.
   Add `spotube://auth` to its redirect URIs.

2. **Paste the client id** into
   `entry/src/main/ets/services/SpotifyAuthService.ets`:

   ```ts
   export const SPOTIFY_CLIENT_ID = '<your client id>';
   ```

   Until this is set, every screen shows a setup banner instead of calling the API.

3. **Open the project** in DevEco Studio. If it rejects `compatibleSdkVersion: "24"`
   in `build-profile.json5`, switch to the marketing version string your installed
   SDK reports (e.g. `"6.0.0(24)"`).

4. **Sign the app** (DevEco → Project Structure → Signing Configs, automatic signing)
   and run.

## Status

| Area | State |
|---|---|
| Project + HAP scaffolding | Done |
| OAuth PKCE (`cryptoFramework`, `Base64Helper`) | Done |
| Token persistence + refresh | Done |
| Spotify REST client (search, library, playlists, artists, user) | Done |
| YouTube Innertube search + stream parsing | Done — **unverified against live responses** |
| Track resolver with 3h URL cache | Done |
| AVPlayer queue with shuffle/repeat/prefetch | Done |
| UI: splash, login, home, search, library, player | Done |
| Background playback (`AVSession`) | Not started |
| Album / artist / playlist detail pages | Not started |
| Downloads, local audio, lyrics | Not started |
| On-device testing | Blocked — needs DevEco Studio |

Nothing has been compiled yet: this repo was authored without DevEco Studio installed.
The Innertube response parsers in particular are written against the documented
structure and will likely need field-name corrections on first run.

## License

BSD-4-Clause — same as upstream SpotTube. See [LICENSE](LICENSE).
