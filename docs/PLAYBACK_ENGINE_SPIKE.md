# Playback Engine Compatibility Spike & License Review

## Context
- `AVPlayer` (`AVFoundation`) is the default playback engine in Simple IPTV (`iOS 17.0+`).
- Real-world IPTV providers (M3U and Xtream Codes) frequently serve streams that `AVPlayer` cannot decode natively:
  - Raw MPEG-TS (`.ts`) live streams
  - Matroska (`.mkv`), AVI (`.avi`), FLV (`.flv`), WMV, and other non-MP4 VOD containers
  - Audio/video codecs outside Apple's native hardware/software decoders (e.g., AC-3/E-AC-3/DTS variants, MPEG-2, certain H.265/HEVC profiles)

## Decision
- Keep `AVPlayerEngine` as the **primary/default** engine for HLS (`.m3u8`), MP4/MOV/M4V, and AirPlay-compatible streams.
- Add `VLCPlayerEngine` backed by `MobileVLCKit` (`3.7.3` via `MobileVLCKit-SPM`) as a **secondary fallback engine** behind `HybridPlaybackEngine` (implementing `PlaybackEngine`):
  - Known non-AVPlayer containers/schemes (`.ts`, `.mkv`, `.avi`, `.flv`, `.wmv`, `rtmp://`, `rtsp://`, etc.) route directly to `VLCPlayerEngine`.
  - Streams started on `AVPlayerEngine` automatically fall back to `VLCPlayerEngine` if `AVPlayer` fails with `unsupportedMedia` or `streamUnavailable`.

## License Review
- `MobileVLCKit` / `libvlc` is licensed under **LGPLv2.1+** (with FFmpeg codecs built under LGPL configuration).
- Distributed as a dynamic binary `.xcframework` via Swift Package Manager (`showbie/MobileVLCKit-SPM`, `3.7.3`), which is compatible with iOS App Store distribution provided LGPL attribution/notices are included in the app's Settings/About acknowledgements.
