import AVFoundation
import AVKit
import SwiftUI
import IPTVCore
import IPTVDomain
import IPTVPlayback

public enum VideoAspectMode: String, CaseIterable {
    case fit = "Fit"
    case fill = "Fill"
    case zoom = "Zoom"

    var videoGravity: AVLayerVideoGravity {
        switch self {
        case .fit: return .resizeAspect
        case .fill: return .resize
        case .zoom: return .resizeAspectFill
        }
    }
}

#if os(iOS)
private struct AVPlayerSurfaceView: UIViewRepresentable {
    let player: AVPlayer
    let aspectMode: VideoAspectMode

    func makeUIView(context: Context) -> PlayerContainerUIView {
        let view = PlayerContainerUIView()
        view.playerLayer.player = player
        view.playerLayer.videoGravity = aspectMode.videoGravity
        return view
    }

    func updateUIView(_ uiView: PlayerContainerUIView, context: Context) {
        uiView.playerLayer.player = player
        uiView.playerLayer.videoGravity = aspectMode.videoGravity
    }
}

private final class PlayerContainerUIView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
}

private struct VLCPlayerSurfaceView: UIViewRepresentable {
    let engine: VLCPlayerEngine

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .black
        engine.attachDrawable(view)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        engine.attachDrawable(uiView)
    }

    static func dismantleUIView(_ uiView: UIView, coordinator: ()) {
        // Drawable is cleared when engine stops; avoid retaining stale UIView.
    }
}

private struct AirPlayRoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.tintColor = .white
        picker.activeTintColor = UIColor(IPTVTheme.Colors.accent)
        return picker
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}
#endif

public struct PlayerOverlayView: View {
    @Bindable var viewModel: AppCoordinatorViewModel
    @State private var aspectMode: VideoAspectMode = .fit
    @State private var showControls = true
    @State private var isLocked = false
    @State private var showTrackSheet = false
    @State private var controlsInteractionToken = 0
    @State private var audioTracks: [MediaTrackOption] = []
    @State private var subtitleTracks: [MediaTrackOption] = []

    private var autoHideTaskKey: String {
        "\(showControls)-\(String(describing: viewModel.playerEngine.state))-\(showTrackSheet)-\(controlsInteractionToken)"
    }

    private var shouldShowCenterTransport: Bool {
        switch viewModel.playerEngine.state {
        case .loading, .failed:
            return false
        default:
            return true
        }
    }

    public init(viewModel: AppCoordinatorViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            #if os(iOS)
            if viewModel.playerEngine.activeBackend == .vlc {
                VLCPlayerSurfaceView(engine: viewModel.playerEngine.vlcEngine)
                    .ignoresSafeArea()
            } else {
                AVPlayerSurfaceView(player: viewModel.playerEngine.avPlayer, aspectMode: aspectMode)
                    .ignoresSafeArea()
            }
            #endif

            if case .loading = viewModel.playerEngine.state {
                ProgressView("Loading stream…")
                    .tint(.white)
                    .foregroundStyle(.white)
                    .padding()
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            } else if case .stalled = viewModel.playerEngine.state {
                ProgressView("Buffering…")
                    .tint(.white)
                    .foregroundStyle(.white)
                    .padding()
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            } else if case .failed(let error) = viewModel.playerEngine.state {
                IPTVErrorStateView(error: error) {
                    viewModel.playerEngine.retry()
                }
                .background(Color.black.opacity(0.85))
            }

            if showControls {
                controlsOverlay
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.2)) {
                showControls.toggle()
            }
            if showControls {
                controlsInteractionToken += 1
            }
        }
        .task(id: autoHideTaskKey) {
            guard showControls,
                  viewModel.playerEngine.state == .playing,
                  !showTrackSheet else { return }
            try? await Task.sleep(for: .seconds(3.5))
            guard !Task.isCancelled,
                  viewModel.playerEngine.state == .playing,
                  !showTrackSheet else { return }
            withAnimation(.easeInOut(duration: 0.25)) {
                showControls = false
            }
        }
        .sheet(isPresented: $showTrackSheet) {
            TrackSelectionSheet(
                audioTracks: audioTracks,
                subtitleTracks: subtitleTracks,
                onSelectAudio: { id in
                    Task { await viewModel.playerEngine.selectAudioTrack(id: id) }
                },
                onSelectSubtitle: { id in
                    Task { await viewModel.playerEngine.selectSubtitleTrack(id: id) }
                }
            )
            .presentationDetents([.medium])
        }
        .statusBarHidden(true)
    }

    private var controlsOverlay: some View {
        VStack {
            // Top bar
            HStack(spacing: IPTVTheme.Spacing.sm) {
                Button {
                    viewModel.closePlayer()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.white)
                }
                .accessibilityLabel("Close player")

                if !isLocked, let req = viewModel.activePlaybackRequest {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(req.title)
                            .font(.headline)
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        if let subtitle = req.subtitle {
                            Text(subtitle)
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.75))
                                .lineLimit(1)
                        }
                    }
                }

                Spacer()

                if !isLocked {
                    #if os(iOS)
                    AirPlayRoutePicker()
                        .frame(width: 32, height: 32)
                        .accessibilityLabel("AirPlay")
                    #endif

                    Button {
                        Task {
                            audioTracks = await viewModel.playerEngine.audioTracks()
                            subtitleTracks = await viewModel.playerEngine.subtitleTracks()
                            showTrackSheet = true
                        }
                    } label: {
                        Image(systemName: "captions.bubble")
                            .font(.title3)
                            .foregroundStyle(.white)
                    }
                    .accessibilityLabel("Audio and subtitles")

                    Button {
                        let all = VideoAspectMode.allCases
                        if let idx = all.firstIndex(of: aspectMode) {
                            aspectMode = all[(idx + 1) % all.count]
                        }
                    } label: {
                        Text(aspectMode.rawValue)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.2))
                            .foregroundStyle(.white)
                            .clipShape(Capsule())
                    }
                    .accessibilityLabel("Aspect ratio \(aspectMode.rawValue)")
                }

                Button {
                    isLocked.toggle()
                } label: {
                    Image(systemName: isLocked ? "lock.fill" : "lock.open")
                        .font(.title3)
                        .foregroundStyle(.white)
                }
                .accessibilityLabel(isLocked ? "Unlock controls" : "Lock controls")
            }
            .padding()
            .background(LinearGradient(colors: [.black.opacity(0.75), .clear], startPoint: .top, endPoint: .bottom))

            Spacer()

            if !isLocked && shouldShowCenterTransport {
                // Center transport controls
                HStack(spacing: IPTVTheme.Spacing.xl) {
                    if viewModel.activePlaybackRequest?.contentType != .live {
                        Button {
                            controlsInteractionToken += 1
                            viewModel.playerEngine.seekBy(deltaSeconds: -Double(viewModel.preferences.seekIncrementSeconds))
                        } label: {
                            Image(systemName: "gobackward.\(viewModel.preferences.seekIncrementSeconds)")
                                .font(.system(size: 30))
                                .foregroundStyle(.white)
                        }
                        .accessibilityLabel("Seek backward \(viewModel.preferences.seekIncrementSeconds) seconds")
                    }

                    Button {
                        controlsInteractionToken += 1
                        viewModel.playerEngine.togglePlayPause()
                    } label: {
                        Image(systemName: viewModel.playerEngine.state == .playing ? "pause.circle.fill" : "play.circle.fill")
                            .font(.system(size: 56))
                            .foregroundStyle(.white)
                    }
                    .accessibilityLabel(viewModel.playerEngine.state == .playing ? "Pause" : "Play")

                    if viewModel.activePlaybackRequest?.contentType != .live {
                        Button {
                            controlsInteractionToken += 1
                            viewModel.playerEngine.seekBy(deltaSeconds: Double(viewModel.preferences.seekIncrementSeconds))
                        } label: {
                            Image(systemName: "goforward.\(viewModel.preferences.seekIncrementSeconds)")
                                .font(.system(size: 30))
                                .foregroundStyle(.white)
                        }
                        .accessibilityLabel("Seek forward \(viewModel.preferences.seekIncrementSeconds) seconds")
                    }
                }

                Spacer()

                // Bottom scrubber for VOD
                if viewModel.activePlaybackRequest?.contentType != .live,
                   viewModel.playerEngine.duration > 0 {
                    VStack(spacing: 4) {
                        Slider(
                            value: Binding(
                                get: { viewModel.playerEngine.currentTime },
                                set: { viewModel.playerEngine.seek(to: $0) }
                            ),
                            in: 0...max(viewModel.playerEngine.duration, 1)
                        )
                        .tint(IPTVTheme.Colors.accent)

                        HStack {
                            Text(formatTime(viewModel.playerEngine.currentTime))
                            Spacer()
                            Text(formatTime(viewModel.playerEngine.duration))
                        }
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.8))
                    }
                    .padding()
                    .background(LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .top, endPoint: .bottom))
                }
            }
        }
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
    }
}

private struct TrackSelectionSheet: View {
    @Environment(\.dismiss) private var dismiss
    let audioTracks: [MediaTrackOption]
    let subtitleTracks: [MediaTrackOption]
    let onSelectAudio: (String) -> Void
    let onSelectSubtitle: (String?) -> Void

    var body: some View {
        NavigationStack {
            List {
                Section("Audio") {
                    if audioTracks.isEmpty {
                        Text("Default audio track only")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(audioTracks) { track in
                            Button {
                                onSelectAudio(track.id)
                                dismiss()
                            } label: {
                                HStack {
                                    Text(track.displayName)
                                    Spacer()
                                    if track.isSelected {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    }
                }

                Section("Subtitles") {
                    Button {
                        onSelectSubtitle(nil)
                        dismiss()
                    } label: {
                        HStack {
                            Text("Off")
                            Spacer()
                            if !subtitleTracks.contains(where: \.isSelected) {
                                Image(systemName: "checkmark")
                            }
                        }
                    }

                    ForEach(subtitleTracks) { track in
                        Button {
                            onSelectSubtitle(track.id)
                            dismiss()
                        } label: {
                            HStack {
                                Text(track.displayName)
                                Spacer()
                                if track.isSelected {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Audio & Subtitles")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
