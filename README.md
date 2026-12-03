# Simple IPTV (iOS)

Native iOS & iPadOS IPTV player built with Swift, SwiftUI, SwiftData, and AVFoundation (`iOS 17.0+`).

## Supported Sources
- **M3U / M3U8**: Remote URL or local `.m3u` / `.m3u8` file import.
- **Xtream Codes API**: Server URL, username, and password.

## Architecture
Modular local Swift Packages wired via [project.yml](project.yml) (XcodeGen):
- `Packages/IPTVCore` — Error taxonomy, `URLValidator`, `LogRedactor`, Design System tokens & components.
- `Packages/IPTVDomain` — Pure Swift domain models, repository protocols, and use cases.
- `Packages/IPTVData` — M3U parser/importer, Xtream API client/importer, XMLTV EPG, SwiftData persistence, Keychain store, VOD downloader.
- `Packages/IPTVPlayback` — `PlaybackEngine` protocol, `AVPlayerEngine`, error classification.
- `Packages/IPTVFeatures` — SwiftUI screens and ViewModels (Home, Live TV, Movies, Series, Downloads, Settings, Playlist Manager).

## Building on macOS
This repository is authored cross-platform and requires macOS + Xcode 15.4+ to compile and run tests:

```bash
brew install xcodegen
xcodegen generate
open SimpleIPTV.xcodeproj
```
