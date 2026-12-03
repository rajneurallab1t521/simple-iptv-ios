# Simple IPTV (iOS) — Agent Instructions

## Product Scope
- Build a native iOS IPTV player (**Simple IPTV**) using Swift and SwiftUI targeting **iOS 17.0+** (iPhone and iPad).
- The only playlist/provider input types are **M3U/M3U8** (remote URL and local file import) and **Xtream Codes API** (server URL, username, password).
- Do not add XSPF, Stalker, MAG, Enigma2, Plex, Jellyfin, Emby, SMB, FTP, or other provider integrations.
- The app does not supply or redistribute channels or media.
- Offline VOD downloads are permitted **only** for VOD items on playlists explicitly authorized by the user (`allowVodDownloads`), never for Live TV or DRM streams.

## Engineering Rules
- Follow modular feature-first architecture (`IPTVCore`, `IPTVDomain`, `IPTVData`, `IPTVPlayback`, `IPTVFeatures`) with MVVM and repository/use-case boundaries.
- Keep networking, parsing, persistence, credentials, and playback out of SwiftUI views.
- Use Swift Concurrency (`async`/`await`, `Task` cancellation) for network and long-running tasks.
- Never block the main actor with parsing, XML processing, image loading, or SwiftData batch writes (use `@ModelActor`).
- Use iOS Keychain for provider secrets. Never store passwords or tokenized URLs in `UserDefaults`, SwiftData, or logs.
- Redact credentials and tokens via `LogRedactor` from logs, analytics, errors, and test output.
- Treat playlists, XMLTV, provider JSON, and all URLs as untrusted input. Enforce `URLValidator`, size limits, timeouts, and defensive decoding.
- Do not invent provider response fields. Handle missing and unexpected values gracefully.
- `AVPlayer` is the default playback engine. Add a secondary engine only after a documented compatibility spike and license review.
- Use accessible labels, Dynamic Type, and responsive iPhone (`TabView`) / iPad (`NavigationSplitView`) layouts.
- Do not copy competitor branding, assets, or screen designs.

## Environment Constraint
- Native iOS compilation, simulator execution, signing, and App Store archiving require **Xcode on macOS** (or a macOS CI runner).
- When authoring on Windows, never claim a Swift/Xcode build or test passed unless it was actually executed on macOS.
