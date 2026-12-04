import AVFoundation
import Foundation
import Observation
import IPTVCore
import IPTVDomain

/// Protocol decoupling SwiftUI player views from AVFoundation.
@MainActor
public protocol PlaybackEngine: AnyObject {
    var state: PlaybackState { get }
    var currentTime: TimeInterval { get }
    var duration: TimeInterval { get }
    var currentRequest: PlaybackRequest? { get }

    func play(request: PlaybackRequest)
    func togglePlayPause()
    func seek(to seconds: TimeInterval)
    func seekBy(deltaSeconds: TimeInterval)
    func retry()
    func stop()

    func audioTracks() async -> [MediaTrackOption]
    func subtitleTracks() async -> [MediaTrackOption]
    func selectAudioTrack(id: String) async
    func selectSubtitleTrack(id: String?) async
}

/// Primary AVPlayer-based playback engine with bounded retries and clean observer teardown.
@MainActor
@Observable
public final class AVPlayerEngine: PlaybackEngine {
    public private(set) var state: PlaybackState = .idle
    public private(set) var currentTime: TimeInterval = 0
    public private(set) var duration: TimeInterval = 0
    public private(set) var currentRequest: PlaybackRequest?

    public let player = AVPlayer()

    private var statusObservation: NSKeyValueObservation?
    private var timeControlObservation: NSKeyValueObservation?
    private var endObserver: NSObjectProtocol?
    private var failedObserver: NSObjectProtocol?
    nonisolated(unsafe) private var periodicTimeObserver: Any?

    private var retryCount = 0
    private let maxRetries = 3
    private var didApplyInitialResume = false

    /// Optional hook invoked before transitioning to `.failed`. Return `true` to handle fallback externally.
    public var onFailure: ((AppError) -> Bool)?

    public init() {
        configureAudioSession()
    }

    deinit {
        // Note: cleanupObservers() is MainActor-isolated; stop() should be called before deallocation.
        if let periodicTimeObserver {
            player.removeTimeObserver(periodicTimeObserver)
        }
    }

    public func play(request: PlaybackRequest) {
        stop()
        currentRequest = request
        retryCount = 0
        didApplyInitialResume = false
        startPlayback(for: request)
    }

    public func togglePlayPause() {
        switch state {
        case .playing:
            player.pause()
            state = .paused
        case .paused, .ended:
            if state == .ended {
                player.seek(to: .zero)
            }
            player.play()
            state = .playing
        default:
            break
        }
    }

    public func seek(to seconds: TimeInterval) {
        guard currentRequest?.contentType != .live else { return }
        let clamped = max(0, min(seconds, duration > 0 ? duration : seconds))
        let target = CMTime(seconds: clamped, preferredTimescale: 600)
        player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero)
        currentTime = clamped
    }

    public func seekBy(deltaSeconds: TimeInterval) {
        seek(to: currentTime + deltaSeconds)
    }

    public func retry() {
        guard let request = currentRequest else { return }
        cleanupObservers()
        retryCount = 0
        startPlayback(for: request)
    }

    public func stop() {
        cleanupObservers()
        player.pause()
        player.replaceCurrentItem(with: nil)
        currentTime = 0
        duration = 0
        state = .idle
    }

    // MARK: - Track Selection

    public func audioTracks() async -> [MediaTrackOption] {
        await mediaOptions(for: .audible)
    }

    public func subtitleTracks() async -> [MediaTrackOption] {
        await mediaOptions(for: .legible)
    }

    public func selectAudioTrack(id: String) async {
        await selectMediaOption(id: id, characteristic: .audible)
    }

    public func selectSubtitleTrack(id: String?) async {
        await selectMediaOption(id: id, characteristic: .legible)
    }

    // MARK: - Private Setup & Observers

    private func startPlayback(for request: PlaybackRequest) {
        state = .loading
        let asset = AVURLAsset(url: request.streamURL)
        let item = AVPlayerItem(asset: asset)
        item.preferredForwardBufferDuration = request.contentType == .live ? 4.0 : 12.0

        attachObservers(to: item, request: request)
        player.replaceCurrentItem(with: item)
        player.play()
    }

    private func attachObservers(to item: AVPlayerItem, request: PlaybackRequest) {
        statusObservation = item.observe(\.status, options: [.new]) { [weak self] observedItem, _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                switch observedItem.status {
                case .readyToPlay:
                    let rawDuration = observedItem.duration.seconds
                    if rawDuration.isFinite && rawDuration > 0 {
                        self.duration = rawDuration
                    }
                    if !self.didApplyInitialResume,
                       request.contentType != .live,
                       let resume = request.resumePositionSeconds,
                       resume > 5 {
                        self.didApplyInitialResume = true
                        self.seek(to: resume)
                    }
                    if self.player.timeControlStatus == .playing {
                        self.state = .playing
                    }
                case .failed:
                    self.handleFailure(observedItem.error)
                case .unknown:
                    break
                @unknown default:
                    break
                }
            }
        }

        timeControlObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] observedPlayer, _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if case .failed = self.state { return }
                switch observedPlayer.timeControlStatus {
                case .playing:
                    self.retryCount = 0
                    self.state = .playing
                case .waitingToPlayAtSpecifiedRate:
                    if self.state == .playing {
                        self.state = .stalled
                    }
                case .paused:
                    if self.state != .idle && self.state != .ended {
                        self.state = .paused
                    }
                @unknown default:
                    break
                }
            }
        }

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.state = .ended
            }
        }

        failedObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] note in
            let error = note.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error
            Task { @MainActor [weak self] in
                self?.handleFailure(error)
            }
        }

        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        periodicTimeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let secs = time.seconds
                if secs.isFinite && secs >= 0 {
                    self.currentTime = secs
                }
            }
        }
    }

    private func handleFailure(_ error: Error?) {
        let classified = PlaybackErrorClassifier.classify(error)
        if classified != .unsupportedMedia && classified != .authenticationFailed && retryCount < maxRetries,
           let request = currentRequest {
            retryCount += 1
            cleanupObservers()
            startPlayback(for: request)
            return
        }
        if let onFailure, onFailure(classified) {
            return
        }
        state = .failed(classified)
    }

    private func cleanupObservers() {
        statusObservation?.invalidate()
        statusObservation = nil
        timeControlObservation?.invalidate()
        timeControlObservation = nil
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
        if let failedObserver {
            NotificationCenter.default.removeObserver(failedObserver)
            self.failedObserver = nil
        }
        if let periodicTimeObserver {
            player.removeTimeObserver(periodicTimeObserver)
            self.periodicTimeObserver = nil
        }
    }

    private func configureAudioSession() {
        #if os(iOS)
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [.allowAirPlay])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            // Non-fatal in unit test / simulator environments without audio hardware.
        }
        #endif
    }

    private func mediaOptions(for characteristic: AVMediaCharacteristic) async -> [MediaTrackOption] {
        guard let item = player.currentItem,
              let group = try? await item.asset.loadMediaSelectionGroup(for: characteristic) else {
            return []
        }
        let selected = item.currentMediaSelection.selectedMediaOption(in: group)
        return group.options.enumerated().map { idx, option in
            let id = "\(characteristic.rawValue)-\(idx)"
            return MediaTrackOption(
                id: id,
                displayName: option.displayName,
                languageCode: option.locale?.identifier,
                isSelected: option == selected
            )
        }
    }

    private func selectMediaOption(id: String?, characteristic: AVMediaCharacteristic) async {
        guard let item = player.currentItem,
              let group = try? await item.asset.loadMediaSelectionGroup(for: characteristic) else {
            return
        }
        guard let id else {
            item.select(nil, in: group)
            return
        }
        for (idx, option) in group.options.enumerated() where "\(characteristic.rawValue)-\(idx)" == id {
            item.select(option, in: group)
            return
        }
    }
}
