import Foundation
import Observation
import IPTVCore
import IPTVDomain
import MobileVLCKit

/// Secondary playback engine backed by MobileVLCKit for broad container/codec support (.ts, .mkv, .avi, .flv, etc.).
@MainActor
@Observable
public final class VLCPlayerEngine: NSObject, PlaybackEngine {
    public private(set) var state: PlaybackState = .idle
    public private(set) var currentTime: TimeInterval = 0
    public private(set) var duration: TimeInterval = 0
    public private(set) var currentRequest: PlaybackRequest?

    public let mediaPlayer = VLCMediaPlayer()

    private var didApplyInitialResume = false
    private var isStopping = false

    /// Optional hook invoked before transitioning to `.failed`. Return `true` to handle fallback externally.
    public var onFailure: ((AppError) -> Bool)?

    public override init() {
        super.init()
        mediaPlayer.delegate = self
    }

    public func attachDrawable(_ drawable: Any?) {
        mediaPlayer.drawable = drawable
    }

    public func play(request: PlaybackRequest) {
        stop()
        currentRequest = request
        didApplyInitialResume = false
        startPlayback(for: request)
    }

    public func togglePlayPause() {
        switch state {
        case .playing:
            mediaPlayer.pause()
            state = .paused
        case .paused, .ended:
            if state == .ended, let request = currentRequest {
                startPlayback(for: request)
            } else {
                mediaPlayer.play()
                state = .playing
            }
        default:
            break
        }
    }

    public func seek(to seconds: TimeInterval) {
        guard currentRequest?.contentType != .live else { return }
        let clamped = max(0, min(seconds, duration > 0 ? duration : seconds))
        mediaPlayer.time = VLCTime(int: Int32(clamped * 1000))
        currentTime = clamped
    }

    public func seekBy(deltaSeconds: TimeInterval) {
        seek(to: currentTime + deltaSeconds)
    }

    public func retry() {
        guard let request = currentRequest else { return }
        didApplyInitialResume = false
        startPlayback(for: request)
    }

    public func stop() {
        isStopping = true
        mediaPlayer.stop()
        mediaPlayer.media = nil
        currentTime = 0
        duration = 0
        state = .idle
        isStopping = false
    }

    public func audioTracks() async -> [MediaTrackOption] {
        let names = mediaPlayer.audioTrackNames as? [String] ?? []
        let indexes = mediaPlayer.audioTrackIndexes as? [NSNumber] ?? []
        let current = mediaPlayer.currentAudioTrackIndex
        return zip(indexes, names).compactMap { indexNum, name in
            let idx = indexNum.int32Value
            guard idx >= 0 else { return nil }
            return MediaTrackOption(
                id: String(idx),
                displayName: name,
                languageCode: nil,
                isSelected: idx == current
            )
        }
    }

    public func subtitleTracks() async -> [MediaTrackOption] {
        let names = mediaPlayer.videoSubTitlesNames as? [String] ?? []
        let indexes = mediaPlayer.videoSubTitlesIndexes as? [NSNumber] ?? []
        let current = mediaPlayer.currentVideoSubTitleIndex
        return zip(indexes, names).compactMap { indexNum, name in
            let idx = indexNum.int32Value
            guard idx >= 0 else { return nil }
            return MediaTrackOption(
                id: String(idx),
                displayName: name,
                languageCode: nil,
                isSelected: idx == current
            )
        }
    }

    public func selectAudioTrack(id: String) async {
        guard let idx = Int32(id) else { return }
        mediaPlayer.currentAudioTrackIndex = idx
    }

    public func selectSubtitleTrack(id: String?) async {
        guard let id, let idx = Int32(id) else {
            mediaPlayer.currentVideoSubTitleIndex = -1
            return
        }
        mediaPlayer.currentVideoSubTitleIndex = idx
    }

    // MARK: - Private

    private func startPlayback(for request: PlaybackRequest) {
        state = .loading
        let media = VLCMedia(url: request.streamURL)
        let cachingMs = request.contentType == .live ? 1500 : 2000
        media.addOptions([
            "network-caching": cachingMs,
            "http-reconnect": true
        ])
        mediaPlayer.media = media
        mediaPlayer.play()
    }

    private func handleStateChange(_ vlcState: VLCMediaPlayerState) {
        guard !isStopping else { return }
        switch vlcState {
        case .opening, .buffering:
            state = (state == .playing) ? .stalled : .loading
        case .playing:
            state = .playing
            updateDurationAndResume()
        case .paused:
            state = .paused
        case .ended:
            state = .ended
        case .error:
            if let onFailure, onFailure(.streamUnavailable) {
                return
            }
            state = .failed(.streamUnavailable)
        case .stopped:
            if case .failed = state { return }
            if state != .idle && state != .ended {
                state = .ended
            }
        case .esAdded:
            break
        @unknown default:
            break
        }
    }

    private func updateDurationAndResume() {
        if let lengthMs = mediaPlayer.media?.length.intValue, lengthMs > 0 {
            duration = TimeInterval(lengthMs) / 1000.0
        }
        if !didApplyInitialResume,
           let request = currentRequest,
           request.contentType != .live,
           let resume = request.resumePositionSeconds,
           resume > 5 {
            didApplyInitialResume = true
            seek(to: resume)
        }
    }
}

extension VLCPlayerEngine: VLCMediaPlayerDelegate {
    nonisolated public func mediaPlayerStateChanged(_ aNotification: Notification) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.handleStateChange(self.mediaPlayer.state)
        }
    }

    nonisolated public func mediaPlayerTimeChanged(_ aNotification: Notification) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            let ms = self.mediaPlayer.time.intValue
            if ms >= 0 {
                self.currentTime = TimeInterval(ms) / 1000.0
            }
            if let lengthMs = self.mediaPlayer.media?.length.intValue, lengthMs > 0 {
                self.duration = TimeInterval(lengthMs) / 1000.0
            }
        }
    }
}
