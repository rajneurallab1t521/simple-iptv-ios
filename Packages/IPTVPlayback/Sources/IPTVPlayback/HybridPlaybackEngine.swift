import AVFoundation
import Foundation
import Observation
import IPTVCore
import IPTVDomain

public enum PlaybackBackend: Equatable, Sendable {
    case avPlayer
    case vlc
}

/// Coordinates AVPlayer (default) and VLCPlayerEngine (secondary fallback for non-native formats).
@MainActor
@Observable
public final class HybridPlaybackEngine: PlaybackEngine {
    public let avEngine = AVPlayerEngine()
    public let vlcEngine = VLCPlayerEngine()

    public private(set) var activeBackend: PlaybackBackend = .avPlayer
    public private(set) var currentRequest: PlaybackRequest?

    private var didFallbackToVLC = false
    private var didTryXtreamTSFallback = false

    public var state: PlaybackState {
        activeEngine.state
    }

    public var currentTime: TimeInterval {
        activeEngine.currentTime
    }

    public var duration: TimeInterval {
        activeEngine.duration
    }

    public var avPlayer: AVPlayer {
        avEngine.player
    }

    private var activeEngine: any PlaybackEngine {
        activeBackend == .avPlayer ? avEngine : vlcEngine
    }

    public init() {
        avEngine.onFailure = { [weak self] _ in
            guard let self else { return false }
            return self.handleAVPlayerFailure()
        }
        vlcEngine.onFailure = { [weak self] _ in
            guard let self else { return false }
            return self.handleVLCFailure()
        }
    }

    public func play(request: PlaybackRequest) {
        stop()
        currentRequest = request
        didFallbackToVLC = false
        didTryXtreamTSFallback = false

        if Self.shouldPreferVLC(for: request.streamURL) {
            activeBackend = .vlc
            vlcEngine.play(request: request)
        } else {
            activeBackend = .avPlayer
            avEngine.play(request: request)
        }
    }

    public func togglePlayPause() {
        activeEngine.togglePlayPause()
    }

    public func seek(to seconds: TimeInterval) {
        activeEngine.seek(to: seconds)
    }

    public func seekBy(deltaSeconds: TimeInterval) {
        activeEngine.seekBy(deltaSeconds: deltaSeconds)
    }

    public func retry() {
        guard let request = currentRequest else { return }
        play(request: request)
    }

    public func stop() {
        avEngine.stop()
        vlcEngine.stop()
        activeBackend = .avPlayer
    }

    public func audioTracks() async -> [MediaTrackOption] {
        await activeEngine.audioTracks()
    }

    public func subtitleTracks() async -> [MediaTrackOption] {
        await activeEngine.subtitleTracks()
    }

    public func selectAudioTrack(id: String) async {
        await activeEngine.selectAudioTrack(id: id)
    }

    public func selectSubtitleTrack(id: String?) async {
        await activeEngine.selectSubtitleTrack(id: id)
    }

    // MARK: - Routing & Fallback

    nonisolated public static func shouldPreferVLC(for url: URL) -> Bool {
        let scheme = url.scheme?.lowercased() ?? ""
        if ["rtmp", "rtmps", "rtsp", "rtsps", "mms", "mmsh", "udp", "rtp"].contains(scheme) {
            return true
        }
        let ext = url.pathExtension.lowercased()
        let vlcExtensions: Set<String> = [
            "ts", "m2ts", "mts", "mkv", "avi", "flv", "wmv",
            "asf", "divx", "vob", "ogm", "ogg", "webm", "rm",
            "rmvb", "3gp", "mpg", "mpeg"
        ]
        return vlcExtensions.contains(ext)
    }

    private func handleAVPlayerFailure() -> Bool {
        guard !didFallbackToVLC, let request = currentRequest else {
            return false
        }
        didFallbackToVLC = true
        avEngine.stop()
        activeBackend = .vlc
        vlcEngine.play(request: request)
        return true
    }

    private func handleVLCFailure() -> Bool {
        guard !didTryXtreamTSFallback,
              let request = currentRequest,
              request.contentType == .live,
              let tsURL = Self.xtreamTSFallbackURL(from: request.streamURL) else {
            return false
        }
        didTryXtreamTSFallback = true
        let fallbackRequest = PlaybackRequest(
            playlistId: request.playlistId,
            contentId: request.contentId,
            contentType: request.contentType,
            title: request.title,
            subtitle: request.subtitle,
            streamURL: tsURL,
            resumePositionSeconds: request.resumePositionSeconds
        )
        currentRequest = fallbackRequest
        vlcEngine.play(request: fallbackRequest)
        return true
    }

    /// Converts an Xtream live `.m3u8` URL (`/live/user/pass/id.m3u8`) to `.ts` for servers that only stream raw MPEG-TS.
    nonisolated public static func xtreamTSFallbackURL(from url: URL) -> URL? {
        guard url.pathExtension.lowercased() == "m3u8",
              url.path.contains("/live/") else {
            return nil
        }
        return url.deletingPathExtension().appendingPathExtension("ts")
    }
}
