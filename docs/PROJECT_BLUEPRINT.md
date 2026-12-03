# iOS IPTV Player — Antigravity Development Blueprint

**Document version:** 1.0  
**Date:** 1 December 2026  
**Target:** iPhone and iPad (iOS)  
**Development environment:** Google Antigravity + Xcode  
**Product model:** IPTV player only — users provide their own authorized playlists and service credentials

---

## 1. Product definition

Build a polished, reliable iOS IPTV player with a premium OTT-style interface. Users connect content from **only these two playlist methods**:

1. **M3U playlist** — remote M3U/M3U8 playlist URL or a locally imported `.m3u` / `.m3u8` file.
2. **Xtream Codes API** — server URL, username and password.

Do not implement other playlist/provider integrations. In particular, exclude XSPF, Stalker Portal, MAG, Enigma2, Plex, Jellyfin, Emby, SMB, FTP and third-party provider-account integrations.

The app is a media player, not an IPTV service. It must not provide, sell, bundle, scrape, proxy, redistribute or promote channel streams or copyrighted media. Users are responsible for supplying playlists and credentials for content they are authorized to access.

### 1.1 Product goals

- A premium, intuitive iPhone and iPad experience.
- Reliable M3U parsing and Xtream account connection.
- Live TV, Movies/VOD and Series browsing.
- EPG / TV guide when data is supplied by the playlist or configured XMLTV source.
- Fast search, favorites, recent history and resume playback.
- Stable playback, clear error states and useful diagnostics.
- Secure handling of provider credentials.
- Free tier and optional premium features through Apple In-App Purchase.
- Maintainable architecture suitable for later Apple TV and Android projects.

### 1.2 Explicit non-goals for version 1

- Android, tvOS, web, Smart TV or desktop applications.
- Supplying IPTV channels, subscriptions or content.
- Recording, downloading or redistributing streams.
- VPN, proxy or geo-restriction bypass.
- User-generated channel directories or public playlist sharing.
- Provider billing or resale.
- Support for every codec, DRM system or streaming protocol regardless of iOS/device capability.
- Backend account system unless a later approved requirement demonstrates it is necessary.

---

## 2. Product decisions and scope

| Area | Version 1 decision |
|---|---|
| Playlist inputs | M3U/M3U8 and Xtream Codes API only |
| M3U sources | Remote URL and local file import |
| Xtream input | Server URL, username, password |
| Content sections | Live TV, Movies, Series |
| EPG | EPG URL from playlist metadata and/or user-configured XMLTV URL |
| Primary UI | SwiftUI |
| Primary playback | AVPlayer / AVFoundation |
| Extended playback | Evaluate a secondary engine only after compatibility testing |
| Local data | SwiftData or SQLite; choose one after a small architecture spike |
| Secret storage | iOS Keychain |
| Cloud sync | Optional later phase; off by default for provider credentials |
| Payments | StoreKit 2 |
| Analytics | Privacy-minimal and opt-in/configurable as legally required |
| Backend | Not required for core playback MVP |
| Minimum iOS | Set after device and framework compatibility review; target a currently supported iOS baseline |

### 2.1 Meaning of “M3U and Xtream only”

The app accepts only the two provider connection types above. M3U8 is treated as an M3U playlist variant, not a third provider type. XMLTV is an EPG data format, not a playlist/provider login type.

The media URL contained inside a playlist may use different delivery protocols. Playback support depends on the actual stream, iOS, hardware, codecs, DRM and selected playback engine. Do not claim “all formats” or universal compatibility.

---

## 3. Market and product benchmarking

Use these products as research references, not as designs to copy:

- **IPTVX:** premium visual organization, content presentation and Apple-platform feel.
- **UHF:** feature depth, playlist organization and advanced playback workflows.
- **IPTV Smarters:** familiar Xtream/M3U onboarding and Live/VOD/Series organization.

Before design sign-off, conduct a fresh App Store review of the current US storefront versions. Record each competitor's current feature availability, price, screenshots, ratings, privacy disclosures and version date in `docs/competitor-review.md`. Do not assume that features or pricing from older reviews remain current.

### Product positioning

Aim for:
- The visual quality and simplicity of a premium streaming service.
- The playlist compatibility and practical controls expected by IPTV users.
- Less clutter than traditional IPTV player interfaces.
- Transparent connection and playback diagnostics.

---

## 4. Recommended technology stack

| Layer | Recommendation | Notes |
|---|---|---|
| Language | Swift | Native iOS |
| UI | SwiftUI | Adaptive iPhone/iPad layouts |
| Architecture | Feature modules + MVVM + repository/use-case boundaries | Avoid a monolithic view model |
| Playback | AVFoundation / AVPlayer | Primary engine; HLS is a first-class iOS path |
| Extended formats | Compatibility spike for a maintained third-party engine | Add only if justified; review license and App Store implications |
| Networking | URLSession | Async/await, cancellation, timeouts |
| Persistence | SwiftData or SQLite | Pick one; avoid dual persistence without reason |
| Secrets | Keychain Services | Passwords and credential-bearing URLs |
| Images | URLSession + bounded disk/memory cache or a maintained image library | Enforce cache limits |
| Purchases | StoreKit 2 | Entitlements and restore purchases |
| Sync | CloudKit, optional later | Do not sync provider passwords by default |
| Tests | XCTest, XCUITest | Unit, integration and UI tests |
| Source control | Git | Feature branches and reviewed changes |
| CI | GitLab CI or another macOS runner | Xcode build/sign/test requires macOS |
| Design | Figma | Tokens, components and screen prototypes |

### 4.1 Important development environment constraint

Antigravity can help plan, edit, review and test code, but **native iOS compilation, simulator use, signing and App Store archiving require Xcode on macOS**. If the main development computer is Windows, use a Mac for the build/test/release stages or a trusted macOS CI runner. Do not assume that a Windows machine can perform the complete Xcode release workflow.

### 4.2 Playback-engine policy

1. Start with AVPlayer for HLS and formats that Apple documents as supported on the target devices and OS versions.
2. Build a playback capability test matrix using real, lawfully obtained sample streams and local test files.
3. If required customer use cases fail with AVPlayer, evaluate a maintained secondary engine such as MobileVLCKit.
4. Before adoption, check the exact library version, license obligations, binary size, privacy manifest requirements, maintenance status, App Store policy and iOS integration.
5. Route playback based on measured compatibility, not filename extension alone.
6. Present a clear “unsupported stream/format” message when no supported engine can play the media.

Do not promise Widevine or PlayReady support through AVPlayer. FairPlay requires an authorized FairPlay Streaming workflow and licensed content. DRM is outside the MVP unless a legitimate provider integration and legal authorization are available.

---

## 5. Functional requirements

Priority definitions:
- **P0:** required for first usable App Store release.
- **P1:** important follow-up release.
- **P2:** optional enhancement.

### 5.1 Onboarding and playlist management — P0

Screens:
- Splash / launch.
- Welcome / getting started.
- Add playlist choice.
- Add M3U playlist.
- Add Xtream account.
- Import local M3U file.
- Connection/loading progress.
- Connection result and error details.
- Playlist manager.

M3U URL flow:
1. User enters playlist name and URL.
2. Validate URL syntax and scheme (`https` preferred; allow `http` only with a clear security warning and user confirmation if permitted by product policy).
3. Fetch with URLSession using timeout, response-size limits and cancellation.
4. Validate response status and content.
5. Parse safely and show a useful summary before saving.
6. Store source URL securely if it contains credentials or tokens.
7. Persist playlist metadata and parsed catalogue.
8. Allow refresh, rename, disable and delete.

Local M3U flow:
1. Use the iOS document picker.
2. Accept `.m3u` and `.m3u8` text playlist files.
3. Enforce file-size and parsing limits.
4. Parse without blocking the main thread.
5. Copy only if necessary into the app sandbox; explain the import behavior.
6. Never execute playlist content as code.

Xtream flow:
- Playlist display name.
- Server/base URL.
- Username.
- Password.
- Optional connection options only if supported by verified provider behavior.
- Validate URL and credentials with a safe API request.
- Fetch account/server information where available.
- Fetch Live categories/channels, VOD categories/items, Series categories/items and EPG data as supported.
- Handle provider-specific response variations defensively.
- Never log credentials or full credential-bearing URLs.

Playlist manager:
- Add, edit, refresh and remove.
- Show last successful refresh.
- Show status: Connected, Refreshing, Needs attention, Expired/Unavailable where reliably determined.
- Support multiple playlists.
- Allow user-defined ordering.
- Allow setting a default playlist.
- Provide a “test connection” action.
- Do not claim a playlist has expired unless the provider response clearly establishes it.

### 5.2 M3U parser — P0

Support common M3U IPTV metadata:
- `#EXTM3U` header and attributes.
- `#EXTINF` duration and display name.
- `tvg-id`, `tvg-name`, `tvg-logo`, `group-title`, `tvg-language`, `tvg-country` and common metadata attributes.
- `#EXTGRP` where encountered.
- `#EXTVLCOPT` only as inert metadata if needed; never execute arbitrary directives.
- Stream URL on the following non-comment line.
- UTF-8 and BOM handling; defensively handle common text encodings where practical.
- CRLF and LF line endings.
- Blank lines and comments.
- Quoted attributes and values containing spaces.
- Missing or malformed optional attributes.
- Duplicate channels and duplicate IDs.
- Large playlists with incremental/background parsing.

Parser rules:
- Treat playlist content as untrusted input.
- Never evaluate or execute playlist directives.
- Set maximum download size, maximum line length, maximum item count and parsing time limits.
- Reject malformed or dangerous URL schemes such as `javascript:` and `file:` for network playback.
- Allow only approved schemes required by the product and tested playback engine.
- Do not fetch every stream URL during playlist import.
- Keep parsing and persistence off the main thread.
- Preserve the original source data only when necessary and with bounded storage.

### 5.3 Xtream integration — P0

Implement a provider adapter around the documented/observed Xtream-compatible API patterns. Since providers can vary, isolate all endpoint assumptions in one module and test against mock responses.

Typical capabilities to evaluate:
- Authentication / account information.
- Live categories and streams.
- VOD categories and streams.
- Series categories and series.
- Season/episode details.
- EPG / short EPG.
- XMLTV URL discovery where supplied.
- Catch-up metadata where provider-supported.

Implementation requirements:
- Build URLs safely using URLComponents and path/query encoding.
- Do not concatenate untrusted strings into URLs.
- Do not hard-code a single provider hostname or endpoint variant.
- Add request timeouts, cancellation and retry policy for transient errors.
- Avoid retrying authentication failures indefinitely.
- Parse JSON defensively; missing fields must not crash the app.
- Handle empty categories, invalid IDs, unexpected data types and partial results.
- Store credentials in Keychain.
- Do not expose passwords in logs, crash reports, analytics, screenshots or support exports.
- Respect provider rate limits and terms.
- Do not implement credential brute forcing or automated password guessing.

### 5.4 Live TV — P0

- Browse channels by playlist and group/category.
- All channels view.
- Favorites.
- Recently watched.
- Search channels.
- Channel logo with fallback artwork.
- Channel title and optional metadata.
- Now/Next program information when EPG is available.
- Previous/next channel.
- Channel list while playback continues where supported.
- Landscape player and portrait browsing.
- Loading, buffering, reconnecting and error states.
- Optional channel number display if the source provides reliable numbering.

### 5.5 Movies / VOD — P0

- Categories and all movies.
- Poster grid/list.
- Search and sort.
- Movie detail view.
- Provider-supplied plot, year, genre, duration and artwork when available.
- Play and resume.
- Favorites.
- Recently watched.
- Playback progress.
- Audio and subtitle selection where available.

Do not invent metadata. Missing provider fields should be omitted or shown as unavailable.

### 5.6 Series — P0

- Series categories and listing.
- Series detail.
- Seasons and episodes.
- Episode title and artwork where supplied.
- Play/resume.
- Continue watching.
- Next episode prompt/autoplay setting.
- Favorites.
- Search.
- Progress tracking.

### 5.7 EPG / TV guide — P0 basic, P1 advanced

Data sources:
- XMLTV URL from M3U header metadata, if present.
- XMLTV URL supplied by Xtream/provider response, if available.
- Optional user-entered XMLTV URL in playlist settings.

Features:
- Now/Next information.
- Current program details.
- Program description and schedule.
- Channel-to-EPG matching.
- Manual channel mapping when automatic matching fails.
- Timezone normalization.
- EPG refresh status.
- Configurable refresh interval.
- EPG cache and retention policy.

Advanced P1:
- Timeline grid.
- Multi-day schedule.
- Program search.
- Reminders.

EPG implementation:
- Parse XMLTV incrementally/streamingly where possible.
- Support gzip only if tested and needed.
- Match primarily by `tvg-id` / XMLTV channel ID; use normalized names only as a fallback.
- Store UTC timestamps and render in the user's local timezone.
- Handle daylight-saving transitions.
- Enforce download size, XML entity and parser safety limits.
- Disable external XML entity resolution to prevent XXE-style attacks.
- Do not block channel browsing while EPG refreshes.

### 5.8 Universal search — P0

Search across the currently selected playlist or all playlists:
- Live channels.
- Movies.
- Series.
- Categories.

Requirements:
- Debounced input.
- Case-insensitive matching.
- Efficient local index for large catalogues.
- Recent searches (optional).
- Empty, loading and no-results states.
- Respect parental restrictions in results.

### 5.9 Favorites and history — P0

- Favorite channels, movies and series.
- Recently watched.
- Continue watching for VOD/episodes.
- Clear history.
- Remove individual history entries.
- Persist progress at sensible intervals and on playback exit.
- Do not claim precise live-TV resume if the provider stream does not support seeking.

### 5.10 Media player — P0

Core controls:
- Play/pause.
- Seek for seekable VOD.
- Full-screen.
- Volume/brightness gestures only if they do not conflict with system controls and are accessible.
- Audio track selection.
- Subtitle selection.
- Aspect ratio / fit options where supported.
- AirPlay through system-supported playback.
- Picture-in-Picture where supported and correctly configured.
- Playback error and retry.
- Stream title and program details.
- Lock/avoid accidental touch controls.
- Resume prompt for VOD.

Reliability:
- Observe AVPlayer item status and playback state.
- Handle stalls, failed-to-end notifications and network changes.
- Provide bounded retry/backoff.
- Distinguish authentication, unavailable stream, unsupported format, network failure and provider error.
- Avoid infinite reconnect loops.
- Release player and observers when leaving playback.
- Prevent duplicate observer registration and retain-cycle leaks.
- Test app background/foreground and audio-session behavior.
- Support VoiceOver and Dynamic Type for controls.

### 5.11 Settings — P0

- Appearance: system/light/dark.
- Default playlist.
- Auto-refresh playlist.
- EPG refresh.
- Player preference.
- Autoplay next episode.
- Resume playback.
- Clear cache.
- Clear history.
- Parental controls.
- Privacy information.
- Terms and support.
- App version/build.

### 5.12 Parental controls — P1

- User-created PIN.
- Lock selected categories or individual content.
- Hide restricted content from search and recommendations.
- Require PIN before playback.
- Secure PIN storage using a salted, slow password hash or Keychain-backed secret; never store a plain PIN.
- Recovery design must not create an insecure bypass.

### 5.13 Premium subscription — P1

Potential premium entitlements:
- More than one playlist (if free tier is limited).
- Advanced EPG.
- Additional interface customization.
- Advanced player preferences.
- Multi-screen only if technically feasible and provider-authorized.
- iCloud sync of non-secret preferences.

Use StoreKit 2:
- Product loading.
- Purchase.
- Transaction verification.
- Entitlement refresh.
- Restore purchases.
- Subscription status.
- Grace-period / billing-retry handling as applicable.
- Clear paywall and terms.
- Test with StoreKit configuration and sandbox.
- Do not use external payment mechanisms to unlock standard in-app digital features unless Apple's current rules explicitly permit the particular case.

---

## 6. UX and visual design specification

### 6.1 Design direction

Create an original premium streaming interface inspired by high-quality OTT applications:
- Dark-first palette with system appearance support.
- Deep charcoal backgrounds rather than pure black everywhere.
- One distinctive accent color.
- Clear hierarchy and generous spacing.
- Rounded cards and subtle depth.
- High-quality poster and channel-logo presentation.
- Restrained animations.
- Consistent iconography.
- Native iOS navigation patterns.
- iPad adaptive layouts.

Do not reproduce competitor screenshots, logos, icons or proprietary layouts.

### 6.2 Main navigation

Recommended iPhone tab bar:
1. Home
2. Live TV
3. Movies
4. Series
5. Settings

Place Guide/EPG within Live TV or as a prominent Live TV sub-navigation item. This avoids an overcrowded tab bar.

On iPad, use NavigationSplitView or a sidebar layout where appropriate.

### 6.3 Screen inventory

| ID | Screen | Priority |
|---|---|---|
| UX-01 | Splash / launch | P0 |
| UX-02 | Welcome / onboarding | P0 |
| UX-03 | Add source selection | P0 |
| UX-04 | Add M3U URL | P0 |
| UX-05 | Import local M3U | P0 |
| UX-06 | Add Xtream credentials | P0 |
| UX-07 | Connecting / progress | P0 |
| UX-08 | Connection result | P0 |
| UX-09 | Playlist manager | P0 |
| UX-10 | Home dashboard | P0 |
| UX-11 | Live TV categories | P0 |
| UX-12 | Live channel list | P0 |
| UX-13 | Live player | P0 |
| UX-14 | EPG Now/Next | P0 |
| UX-15 | EPG program details | P0 |
| UX-16 | Movies catalogue | P0 |
| UX-17 | Movie details | P0 |
| UX-18 | VOD player | P0 |
| UX-19 | Series catalogue | P0 |
| UX-20 | Series details | P0 |
| UX-21 | Season / episode list | P0 |
| UX-22 | Search | P0 |
| UX-23 | Favorites | P0 |
| UX-24 | Continue watching / history | P0 |
| UX-25 | Player audio/subtitle sheet | P0 |
| UX-26 | Settings | P0 |
| UX-27 | Playlist settings | P0 |
| UX-28 | Parental controls | P1 |
| UX-29 | Premium paywall | P1 |
| UX-30 | Purchase/restore state | P1 |
| UX-31 | Diagnostics / support | P1 |

For every screen, design:
- Loading state.
- Empty state.
- Error state.
- Offline state where relevant.
- Accessibility labels and focus order.
- Small and large device layouts.

### 6.4 Design deliverables

Before implementation, create:
- Color and typography tokens.
- Spacing scale.
- Button, card, row, tab and sheet components.
- Poster and channel-logo components.
- Loading skeletons.
- Empty/error state components.
- Player control prototypes.
- Figma clickable prototype.
- iPhone and iPad responsive rules.

---

## 7. Application architecture

Use a modular feature-first architecture. Keep provider parsing, networking, storage and playback independent of SwiftUI views.

```text
IPTVPlayer/
├── App/
│   ├── IPTVPlayerApp.swift
│   ├── AppCoordinator.swift
│   └── AppDependencies.swift
├── Core/
│   ├── DesignSystem/
│   ├── Networking/
│   ├── Persistence/
│   ├── Security/
│   ├── Logging/
│   ├── Diagnostics/
│   └── Utilities/
├── Domain/
│   ├── Models/
│   ├── Repositories/
│   └── UseCases/
├── Data/
│   ├── M3U/
│   ├── Xtream/
│   ├── EPG/
│   ├── LocalStore/
│   └── Mappers/
├── Playback/
│   ├── PlaybackCoordinator/
│   ├── AVPlayerEngine/
│   ├── EngineSelection/
│   └── PlaybackModels/
├── Features/
│   ├── Onboarding/
│   ├── PlaylistManager/
│   ├── Home/
│   ├── LiveTV/
│   ├── Guide/
│   ├── Movies/
│   ├── Series/
│   ├── Search/
│   ├── Favorites/
│   ├── History/
│   ├── Settings/
│   ├── ParentalControls/
│   └── Subscription/
├── Resources/
│   ├── Assets.xcassets/
│   ├── Localizable.xcstrings
│   └── PreviewContent/
└── Tests/
    ├── UnitTests/
    ├── IntegrationTests/
    └── UITests/
```

### 7.1 Dependency rules

- SwiftUI views depend on view models, not directly on URLSession or database APIs.
- View models call use cases.
- Use cases depend on repository protocols.
- M3U and Xtream are separate data-source adapters that map into shared domain models.
- Playback features depend on a `PlaybackEngine` abstraction.
- AVPlayer implementation must not leak into unrelated feature modules.
- Keychain access is isolated behind a credential-store protocol.
- No secrets in domain display models or analytics payloads.

### 7.2 Core domain models

Define stable domain models independent of provider JSON/M3U details:

- `Playlist`: id, displayName, sourceType (`m3u` or `xtream`), createdAt, updatedAt, lastRefreshAt, status.
- `Channel`: id, playlistId, providerId, name, streamURLReference, logoURL, groupId, tvgId, number, metadata.
- `Category`: id, playlistId, type, name, sortOrder.
- `Movie`: id, playlistId, providerId, name, streamURLReference, posterURL, metadata.
- `Series`: id, playlistId, providerId, name, posterURL, metadata.
- `Episode`: id, seriesId, seasonNumber, episodeNumber, streamURLReference, metadata.
- `EPGChannel`: id, displayName, iconURL.
- `EPGProgram`: id, channelId, startUTC, endUTC, title, description.
- `Favorite`: id, contentType, contentId, playlistId, createdAt.
- `WatchProgress`: contentId, position, duration, updatedAt.
- `PlaybackHistory`: contentId, startedAt, endedAt, result.
- `PlaylistCredentialReference`: Keychain reference only; never the secret itself.

Use stable identifiers. Do not rely only on channel names, which may be duplicated or changed.

---

## 8. Data and storage design

### 8.1 Local persistence

Choose SwiftData for a straightforward Swift-native implementation or SQLite if testing demonstrates a need for more explicit query/index control. Do not build both.

Suggested tables/entities:
- Playlists
- Categories
- Channels
- Movies
- Series
- Episodes
- EPGChannels
- EPGPrograms
- Favorites
- WatchProgress
- PlaybackHistory
- AppPreferences

### 8.2 Credential storage

Use Keychain for:
- Xtream password.
- Xtream username if treated as sensitive by the product.
- Credential-bearing M3U URLs.
- Any provider token or secret.

Persist only a Keychain reference in the database. Redact credentials from URLs before logging or displaying diagnostics. Do not put secrets in UserDefaults, source files, test snapshots, analytics or crash logs.

### 8.3 Caching

- Cache parsed catalogue data.
- Cache poster/logo images with size limits.
- Cache EPG with a retention policy.
- Use ETag / Last-Modified where provider servers support them.
- Avoid downloading the entire catalogue on every app launch.
- Provide user-controlled cache clearing.
- Ensure expired or deleted playlist data is removed.

### 8.4 Data refresh strategy

- Refresh manually on demand.
- Optional automatic refresh with conservative intervals.
- Do not refresh repeatedly on every tab switch.
- Use cancellation and deduplication.
- Preserve the last known good catalogue if a refresh fails.
- Show the timestamp of the last successful refresh.
- Apply incremental updates where practical.

---

## 9. Networking and provider reliability

### 9.1 Network layer

Create a shared networking client with:
- URLSession async/await.
- Request timeout configuration.
- Response-size limits.
- Cancellation.
- HTTP status validation.
- Content-type validation where useful.
- Safe URL construction.
- Redacted structured logs.
- Bounded retry/backoff for transient failures.
- Reachability hints without treating reachability as proof that a server works.

### 9.2 Error taxonomy

Map low-level errors to user-friendly errors:
- Invalid playlist URL.
- Playlist file not found.
- Unsupported playlist structure.
- Empty playlist.
- Authentication failed.
- Provider unavailable.
- Rate limited.
- Network timeout.
- Stream unavailable.
- Unsupported media.
- EPG unavailable.
- Parsing limit exceeded.

Show a useful action for each error: edit credentials, retry, refresh, choose another channel or contact the provider.

### 9.3 Server-side request forgery and unsafe URL protections

Because users supply URLs, protect the app:
- Allow only explicitly supported URL schemes.
- Reject local file URLs and executable schemes.
- Do not access loopback, link-local or private-network destinations unless the product has a clearly justified, user-controlled local-network feature and a safe design.
- Prevent redirects from silently changing to prohibited schemes or unsafe destinations.
- Apply response and redirect limits.
- Do not fetch URLs embedded in arbitrary metadata unless the feature requires it.
- Treat logos, EPG URLs and stream URLs as untrusted.
- Avoid sending credentials to a different host after redirects.
- Explain local-network access if a legitimate feature needs it.

---

## 10. Security, privacy and legal readiness

- Store secrets in Keychain.
- Use HTTPS whenever supported by the provider.
- Warn users when a provider requires unencrypted HTTP.
- Never log credentials, full authenticated URLs or stream tokens.
- Minimize analytics and diagnostics.
- Do not collect viewing history on a server in the MVP.
- Provide privacy policy and terms.
- Provide data deletion and cache clearing.
- Review third-party library licenses and attribution obligations.
- Use only authorized test streams and artwork.
- Do not bundle copyrighted channels, sample credentials or real provider playlists.
- Do not implement recording or downloading without a separate rights and legal review.
- Prepare an App Review demo mode using lawful sample content if a reviewer cannot access user-supplied provider content.
- Review Apple's current App Review Guidelines before each submission.

---

## 11. Monetization

### 11.1 Suggested launch model

Free:
- One playlist.
- M3U and Xtream connection.
- Live TV, Movies and Series.
- Basic search and favorites.
- Basic EPG.
- Core playback controls.

Premium candidates:
- Multiple playlists.
- Advanced EPG.
- Additional themes and layout customization.
- Advanced player preferences.
- iCloud sync of non-secret app preferences.
- Enhanced playlist organization.

Avoid paywalling basic app reliability or misleading users about provider subscriptions.

### 11.2 StoreKit 2 implementation

- Configure products in App Store Connect.
- Use StoreKit 2 purchase APIs.
- Verify transactions and current entitlements.
- Implement restore purchases.
- Handle cancellation, expiry, billing retry and grace periods.
- Keep premium gating in a single entitlement service.
- Test with StoreKit configuration and sandbox accounts.
- Clearly disclose subscription duration, price and renewal terms.

Pricing should be tested with the market; do not hard-code pricing strings in the UI.

---

## 12. Testing strategy and acceptance criteria

### 12.1 Unit tests

M3U:
- Valid minimal playlist.
- Multiple `#EXTINF` attributes.
- Quoted values and spaces.
- Unicode and BOM.
- CRLF/LF.
- Missing logo/group/tvg-id.
- Duplicate channels.
- Invalid URL schemes.
- Malformed lines.
- Large playlist and configured limits.

Xtream:
- Successful account response.
- Invalid credentials.
- Empty categories.
- Missing optional JSON keys.
- Unexpected JSON types.
- Server timeout.
- Rate limiting.
- Invalid server URL.
- Credential redaction.

EPG:
- Correct channel ID mapping.
- Fallback name matching.
- UTC/local timezone conversion.
- Daylight-saving transition.
- Missing program fields.
- Malformed XML.
- XXE protection.
- Oversized document rejection.

Playback:
- Ready, playing, paused, stalled, ended and failed states.
- Retry limit.
- Observer cleanup.
- Background/foreground transitions.
- Audio/subtitle selection where available.

### 12.2 Integration tests

Use mock HTTP servers/fixtures. Do not rely on commercial IPTV accounts or live third-party services in automated CI.

Test:
- M3U URL import → parse → browse → play test stream.
- Local M3U import → parse → browse.
- Xtream mock login → categories → catalogue.
- EPG import → channel mapping → Now/Next.
- Playlist refresh preserving last good data.
- Keychain save/load/delete.
- StoreKit sandbox purchase and restore.

### 12.3 UI tests

- First launch onboarding.
- Add M3U.
- Import local playlist.
- Add Xtream account.
- Switch playlists.
- Browse Live TV.
- Browse Movies and Series.
- Search.
- Favorite/unfavorite.
- Playback and player controls.
- Error and empty states.
- Settings and parental controls.

### 12.4 Device and network matrix

Test on:
- Small and large iPhones.
- At least one iPad.
- Minimum supported iOS version.
- Latest public iOS version available at release.
- Wi-Fi and cellular.
- Slow, intermittent and offline networks.
- Background/foreground.
- AirPlay-compatible receiver where available.
- Picture-in-Picture where supported.

### 12.5 Release acceptance criteria

A build is not release-ready until:
- Both supported source types work end-to-end.
- No third playlist type appears in UI or code scope.
- Credentials are not exposed in logs or local plaintext settings.
- Large playlist import does not freeze the UI.
- Invalid playlist/provider data cannot crash the app.
- Playback errors are understandable and recoverable.
- Search, favorites and history work across app relaunch.
- EPG mapping and timezone behavior are verified.
- Accessibility basics are tested.
- StoreKit purchase/restore works if subscriptions are enabled.
- Privacy policy, terms, screenshots and App Review notes are ready.
- No placeholder screens, sample secrets or unlicensed content remain.

---

## 13. Delivery roadmap

A realistic first release for a small experienced team is approximately 14–18 weeks. A solo developer using Antigravity should plan for a longer period because generated code still requires review, device testing and debugging.

| Sprint | Duration | Deliverables |
|---|---:|---|
| 0. Discovery | 1 week | Requirements, competitor review, technical spikes |
| 1. UX and architecture | 1–2 weeks | Figma, design system, Xcode project, module boundaries |
| 2. Foundation | 1 week | Navigation, networking, persistence, Keychain, logging |
| 3. M3U | 1–2 weeks | URL/file import, parser, playlist manager |
| 4. Xtream | 1–2 weeks | Login, account, Live/VOD/Series catalogue adapters |
| 5. Live TV | 1 week | Categories, channel list, favorites, player integration |
| 6. VOD and Series | 1–2 weeks | Details, seasons, episodes, resume |
| 7. EPG | 1–2 weeks | XMLTV, mapping, Now/Next, guide UI |
| 8. Search and history | 1 week | Global search, favorites, progress/history |
| 9. Player hardening | 1–2 weeks | Error handling, PiP, AirPlay, subtitles, compatibility |
| 10. Premium | 1 week | StoreKit 2 and entitlement gating, if in launch scope |
| 11. QA and release | 2 weeks | Regression, performance, privacy, TestFlight, App Store |

### Milestone gates

- **Gate A:** Product scope and screen prototypes approved.
- **Gate B:** M3U parser passes fixture suite.
- **Gate C:** Xtream adapter passes mock integration suite.
- **Gate D:** Live TV and VOD playback work with lawful test streams.
- **Gate E:** EPG mapping and timezone tests pass.
- **Gate F:** Security and privacy review passes.
- **Gate G:** TestFlight acceptance completed.
- **Gate H:** App Store submission package complete.

---

## 14. Antigravity workspace setup

### 14.1 Create the project

1. Create a Git repository named `ios-iptv-player`.
2. Open the repository as an Antigravity workspace.
3. On a Mac, create/open the native Xcode project. If authoring on Windows, create the repository and documentation there, then build on a Mac.
4. Add this blueprint as `docs/PROJECT_BLUEPRINT.md`.
5. Create the project rule file(s) supported by the installed Antigravity version.
6. Ask Antigravity to inspect the workspace and produce an implementation plan before allowing code changes.
7. Review every plan and diff. Do not ask the agent to generate the entire application in one prompt.

Antigravity supports planning artifacts, task lists and code-diff review. Use the plan → review → implement → verify loop for each milestone. Check the current Antigravity documentation for the exact UI and rules/skills format because the product evolves.

### 14.2 Suggested repository structure

```text
ios-iptv-player/
├── AGENTS.md
├── README.md
├── docs/
│   ├── PROJECT_BLUEPRINT.md
│   ├── PRODUCT_REQUIREMENTS.md
│   ├── ARCHITECTURE.md
│   ├── UI_UX_SPEC.md
│   ├── DATA_MODELS.md
│   ├── M3U_SPEC.md
│   ├── XTREAM_SPEC.md
│   ├── EPG_SPEC.md
│   ├── PLAYBACK_SPEC.md
│   ├── SECURITY_PRIVACY.md
│   ├── TEST_PLAN.md
│   ├── RELEASE_CHECKLIST.md
│   └── decisions/
├── Antigravity/
│   ├── rules/
│   └── skills/
├── IPTVPlayer/
│   ├── App/
│   ├── Core/
│   ├── Domain/
│   ├── Data/
│   ├── Playback/
│   ├── Features/
│   ├── Resources/
│   └── Tests/
├── IPTVPlayer.xcodeproj/
└── .gitignore
```

Adapt the exact Antigravity rule/skill locations to the current version. Keep project-specific engineering instructions in a version-controlled file such as `AGENTS.md` as well, so they remain visible to developers and other coding tools.

### 14.3 Project agent instructions (`AGENTS.md`)

Use the following as the initial project instruction content:

```markdown
# IPTV Player — Agent Instructions

## Product scope
- Build a native iOS IPTV player using Swift and SwiftUI.
- The only playlist/provider input types are M3U/M3U8 and Xtream Codes API.
- M3U supports remote URL and local file import.
- Xtream supports server URL, username and password.
- Do not add XSPF, Stalker, MAG, Plex, Jellyfin, Emby, SMB, FTP or other provider integrations.
- The app does not supply or redistribute channels or media.

## Engineering rules
- Follow modular feature-first architecture with MVVM and repository/use-case boundaries.
- Keep networking, parsing, persistence, credentials and playback out of SwiftUI views.
- Use async/await and cancellation for network and long-running tasks.
- Never block the main thread with parsing, XML processing, image loading or database work.
- Use Keychain for provider secrets. Never store passwords in UserDefaults or plaintext database fields.
- Redact credentials and tokens from logs, analytics, errors and test output.
- Treat playlists, XMLTV, provider JSON and all URLs as untrusted input.
- Add size limits, timeouts, safe URL validation and defensive parsing.
- Do not invent provider response fields. Handle missing and unexpected values.
- AVPlayer is the default playback engine. Add a secondary engine only after a documented compatibility spike and license review.
- Never claim universal codec, protocol or DRM support.
- Use accessible labels, Dynamic Type and responsive iPhone/iPad layouts.
- Do not copy competitor branding, assets or screen designs.

## Agent workflow
1. Read the relevant documents in `docs/`.
2. Inspect the existing code before changing it.
3. Propose a concise implementation plan and files affected.
4. Wait for approval for architecture changes, dependencies, credentials, signing, purchases or destructive operations.
5. Implement one small milestone at a time.
6. Add/update unit and integration tests with each feature.
7. Run available tests and report exact results; never claim tests passed if they were not run.
8. Review the final diff for security, accessibility, performance and scope creep.
9. Update documentation and the task tracker.
10. Do not silently change product requirements.

## Quality bar
- No placeholder implementations presented as complete.
- No hard-coded credentials or production provider URLs.
- No secrets in screenshots or sample fixtures.
- No unlicensed content or copyrighted test streams.
- No unbounded retries, downloads, caches or parsing.
- Explain limitations and unresolved issues explicitly.
```

---

## 15. Antigravity master prompt

Paste this into Antigravity after adding this blueprint and `AGENTS.md` to the workspace:

```text
You are the principal iOS architect and technical lead for this repository.

Read AGENTS.md and docs/PROJECT_BLUEPRINT.md completely before taking action.

PRODUCT:
Build a premium native iOS IPTV player using Swift and SwiftUI. The only supported playlist input types are:
1. M3U/M3U8 via remote URL or local file.
2. Xtream Codes API via server URL, username and password.

The app must support Live TV, Movies/VOD, Series, EPG when supplied, search, favorites, history/resume, playlist management, secure credential storage and a premium OTT-style interface.

STRICT SCOPE:
Do not implement XSPF, Stalker Portal, MAG, Enigma2, Plex, Jellyfin, Emby, SMB, FTP or any other provider/playlist integration. Do not supply or redistribute media. Do not promise all codecs, all protocols or universal DRM support.

TECHNICAL DIRECTION:
- Swift + SwiftUI.
- Modular feature-first architecture.
- MVVM with domain/use-case/repository boundaries.
- URLSession async/await.
- AVPlayer/AVFoundation as the initial playback engine.
- Keychain for secrets.
- SwiftData or SQLite, selected after a short documented evaluation.
- StoreKit 2 only when the subscription milestone is approved.
- XCTest and XCUITest.
- iPhone and iPad adaptive UI.

IMPORTANT:
Do not generate the whole application immediately.
First perform a repository and requirements analysis. Identify missing decisions, risks, dependencies and platform constraints. Produce:
1. Architecture proposal.
2. Feature/module breakdown.
3. Screen inventory.
4. Data model proposal.
5. Security and privacy threat review.
6. Test strategy.
7. Sprint/task plan with dependencies.
8. Exact files/folders to create first.

Then STOP and request approval of the plan.

After approval, implement in small milestones in this order:
A. Xcode project and design system foundation.
B. Domain models, persistence and Keychain abstraction.
C. M3U parser with fixture-driven tests.
D. M3U remote URL and local file import.
E. Xtream API adapter with mocked responses and tests.
F. Playlist manager and catalogue browsing.
G. Live TV and AVPlayer integration.
H. Movies and Series.
I. XMLTV EPG and channel mapping.
J. Search, favorites, history and resume.
K. Player hardening and optional supported iOS playback features.
L. StoreKit 2, if approved.
M. Accessibility, security, performance, regression and release readiness.

For each milestone:
- State the goal and acceptance criteria.
- Inspect existing code before editing.
- Make the smallest coherent set of changes.
- Add tests.
- Run tests when the environment permits.
- Report commands run and actual outcomes.
- Review diffs for secrets, unsafe URL handling, main-thread work, memory leaks, scope creep and accessibility.
- Update docs and task status.
- Stop if a requirement is ambiguous or a dependency has licensing/security implications.

Do not claim a build or test succeeded unless it was actually executed successfully. If Xcode/macOS is unavailable, clearly identify what could not be built or tested and provide the exact next step for a Mac environment.
```

---

## 16. Step-by-step Antigravity execution prompts

Use one prompt at a time. Review the plan and diff before moving to the next.

### Prompt 1 — Requirements and architecture

```text
Read AGENTS.md and docs/PROJECT_BLUEPRINT.md. Do not write application code yet. Produce an architecture decision record covering module boundaries, data flow, persistence choice, Keychain design, M3U/Xtream adapter contracts, playback abstraction, EPG strategy, security risks and testing approach. Identify any unresolved decisions. Wait for my approval.
```

### Prompt 2 — UX and design system

```text
Implement only the approved design-system foundation and navigation shell. Create reusable color, typography, spacing, button, card, tab, loading, empty and error components. Build responsive iPhone and iPad layouts. Use mock data only. Do not implement playlist networking or playback. Add previews and UI tests for navigation.
```

### Prompt 3 — Domain and persistence

```text
Implement the approved domain models, repository protocols, persistence layer and Keychain credential-store abstraction. Add migrations/versioning strategy and unit tests. Do not add provider API calls yet. Verify that secrets are never stored in plaintext persistence or logs.
```

### Prompt 4 — M3U parser

```text
Implement a standalone, defensive M3U/M3U8 parser using the M3U specification in docs/M3U_SPEC.md. Support common EXTINF attributes, quoted values, Unicode/BOM, line-ending variants and malformed optional metadata. Treat input as untrusted. Add explicit file-size, line-length, item-count and time limits. Create comprehensive fixture-based unit tests. Do not implement Xtream in this task.
```

### Prompt 5 — M3U import

```text
Implement remote M3U URL import and local .m3u/.m3u8 file import. Use URLSession and the iOS document picker. Add cancellation, timeouts, safe URL validation, response-size limits, clear errors and secure storage for credential-bearing source URLs. Preserve the last successful catalogue if refresh fails. Add integration tests with mocked responses.
```

### Prompt 6 — Xtream adapter

```text
Implement the Xtream Codes adapter behind the approved provider repository interface. Use URLComponents and safe encoding. Add mock fixtures for account, Live categories/streams, VOD categories/items, Series categories/items and episode details where available. Handle provider variation, missing fields, timeouts, invalid credentials and rate limiting. Redact all credentials. Do not add other provider types.
```

### Prompt 7 — Live TV and player

```text
Implement Live TV browsing and the AVPlayer-based playback coordinator. Add loading, buffering, retry and typed error states. Clean up observers and player resources correctly. Use only lawful local or mock test streams. Do not claim unsupported format support. Add playback state tests and a documented device test matrix.
```

### Prompt 8 — VOD and Series

```text
Implement Movies and Series catalogue screens using the shared domain models. Add detail views, categories, search integration, favorites and playback progress/resume. Handle missing artwork and metadata. Add unit and UI tests.
```

### Prompt 9 — EPG

```text
Implement XMLTV EPG ingestion from an explicitly configured or provider-supplied EPG URL. Map by channel ID first, then safe normalized-name fallback. Parse safely with document-size limits and external entity resolution disabled. Normalize times to UTC and display in local time. Add tests for timezone and daylight-saving behavior.
```

### Prompt 10 — Release hardening

```text
Perform a release-readiness audit against docs/PROJECT_BLUEPRINT.md and docs/RELEASE_CHECKLIST.md. Do not add new features. Identify and fix verified defects in security, credential redaction, parsing limits, memory management, accessibility, error handling and performance. Run all available tests and report exact results, remaining risks and anything requiring a physical iPhone or macOS/Xcode validation.
```

---

## 17. Definition of Done for every feature

A feature is complete only when:
- Requirements and acceptance criteria are documented.
- Loading, empty, error and success states exist.
- Accessibility has been considered.
- Unit tests cover core logic.
- Integration/UI tests are added where appropriate.
- No secrets are exposed.
- Long-running work is cancellable and off the main thread.
- Error messages are actionable.
- Documentation is updated.
- The diff has been reviewed.
- Build/test status is reported accurately.

---

## 18. Release checklist

### Product
- [ ] Only M3U/M3U8 and Xtream connection methods are present.
- [ ] M3U URL and local-file import work.
- [ ] Xtream login and catalogue loading work.
- [ ] Live TV, Movies and Series work.
- [ ] EPG works when valid data is supplied.
- [ ] Search, favorites and history work.
- [ ] Unsupported streams show clear errors.

### Engineering
- [ ] No main-thread parsing or blocking network work.
- [ ] Network requests have timeouts and cancellation.
- [ ] Parsing and response-size limits are enforced.
- [ ] Keychain is used for secrets.
- [ ] Credentials are redacted from logs and diagnostics.
- [ ] Cache limits and cleanup are implemented.
- [ ] Memory and observer lifecycle reviewed.
- [ ] Unit, integration and UI tests pass on the release environment.

### Apple release
- [ ] Xcode archive succeeds on macOS.
- [ ] Signing and provisioning are configured.
- [ ] App icon and screenshots are final.
- [ ] Privacy policy and support URL are live.
- [ ] App Privacy disclosures are accurate.
- [ ] Subscription metadata and restore flow are verified, if applicable.
- [ ] Review notes explain user-supplied playlist behavior.
- [ ] Demo mode or lawful reviewer test data is available if needed.
- [ ] Current App Review Guidelines have been checked.
- [ ] TestFlight feedback is resolved.

---

## 19. Risks and mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| Provider API differences | Xtream connection may vary | Adapter isolation, fixtures, defensive decoding |
| Malformed/huge playlists | Crashes or UI freeze | Parser limits, background parsing, tests |
| Unsupported codecs/protocols | Playback failure | AVPlayer-first compatibility matrix; optional licensed secondary engine |
| Poor provider stream quality | Buffering and complaints | Clear diagnostics; explain provider/network dependency |
| Credential leakage | Severe privacy/security issue | Keychain, redaction, security tests |
| Incorrect EPG mapping | Wrong guide information | ID-first mapping and manual correction |
| App Store rejection | Release delay | Legal content model, accurate metadata, policy review |
| Third-party engine license | Compliance and distribution risk | Review exact dependency license before integration |
| Windows-only development | Cannot build/sign iOS app locally | Use Mac/Xcode or macOS CI runner |

---

## 20. Official references

Use these as the authoritative starting points and re-check them during implementation:

- [Google Antigravity documentation](https://antigravity.google/docs/overview)
- [Google Antigravity IDE workflows and customization documentation](https://antigravity.google/docs/ide-workflows)
- [Google Codelab: Getting Started with Antigravity IDE](https://codelabs.developers.google.com/getting-started-agy-ide)
- [Apple AVPlayer documentation](https://developer.apple.com/documentation/avfoundation/avplayer)
- [Apple AVFoundation documentation](https://developer.apple.com/documentation/avfoundation)
- [Apple SwiftUI documentation](https://developer.apple.com/documentation/swiftui)
- [Apple Keychain Services documentation](https://developer.apple.com/documentation/security/keychain_services)
- [Apple StoreKit documentation](https://developer.apple.com/documentation/storekit)
- [Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)

---

## 21. Final implementation recommendation

Build the product in this order:

1. Lock the M3U/Xtream-only scope.
2. Approve the screen designs and design system.
3. Prove the M3U parser and Xtream adapter with test fixtures.
4. Prove AVPlayer compatibility with lawful sample streams.
5. Build Live TV, then Movies and Series.
6. Add XMLTV EPG, search, favorites and history.
7. Harden security, performance and accessibility.
8. Add StoreKit premium features only after the core player is stable.
9. Complete physical-device testing and App Store review preparation.

**Do not ask Antigravity to “build the whole IPTV app” in one instruction.** Use the master prompt, approve its plan, and execute the milestones individually. This makes the work reviewable, testable and much less likely to produce a visually polished but unreliable application.
