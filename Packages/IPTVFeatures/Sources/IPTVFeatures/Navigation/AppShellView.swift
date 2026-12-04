import SwiftUI
import IPTVCore
import IPTVDomain

public enum AppTab: String, CaseIterable, Identifiable, Hashable {
    case home = "Home"
    case liveTV = "Live TV"
    case movies = "Movies"
    case series = "Series"
    case settings = "Settings"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .home: return "house.fill"
        case .liveTV: return "tv.fill"
        case .movies: return "film.fill"
        case .series: return "play.rectangle.on.rectangle.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

/// Adaptive root shell: TabView on iPhone (compact width) and NavigationSplitView on iPad (regular width).
public struct AppShellView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Bindable private var viewModel: AppCoordinatorViewModel
    @State private var selectedTab: AppTab = .home
    @State private var showAddSourceSheet = false
    @State private var showSearchSheet = false
    @State private var pinInput = ""
    @State private var pinError = false

    public init(viewModel: AppCoordinatorViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                NavigationSplitView {
                    List(
                        selection: Binding<AppTab?>(
                            get: { selectedTab },
                            set: { if let newValue = $0 { selectedTab = newValue } }
                        )
                    ) {
                        ForEach(AppTab.allCases) { tab in
                            Label(tab.rawValue, systemImage: tab.systemImage)
                                .tag(tab)
                        }
                    }
                    .navigationTitle("Simple IPTV")
                } detail: {
                    tabContent(for: selectedTab)
                }
            } else {
                TabView(selection: $selectedTab) {
                    ForEach(AppTab.allCases) { tab in
                        NavigationStack {
                            tabContent(for: tab)
                        }
                        .tabItem {
                            Label(tab.rawValue, systemImage: tab.systemImage)
                        }
                        .tag(tab)
                    }
                }
            }
        }
        .tint(IPTVTheme.Colors.accent)
        .preferredColorScheme(.dark)
        .task {
            await viewModel.bootstrap()
        }
        .sheet(isPresented: $showAddSourceSheet) {
            AddSourceSheet(viewModel: viewModel)
        }
        .sheet(isPresented: $showSearchSheet) {
            UniversalSearchSheet(viewModel: viewModel)
        }
        .alert(
            "Parental PIN Required",
            isPresented: Binding(
                get: { viewModel.pendingLockedPlaybackRequest != nil },
                set: { if !$0 { viewModel.pendingLockedPlaybackRequest = nil; pinInput = ""; pinError = false } }
            )
        ) {
            SecureField("Enter PIN", text: $pinInput)
            Button("Cancel", role: .cancel) {
                viewModel.pendingLockedPlaybackRequest = nil
                pinInput = ""
                pinError = false
            }
            Button("Unlock") {
                Task {
                    let ok = await viewModel.unlockAndPlayPending(pin: pinInput)
                    pinInput = ""
                    pinError = !ok
                }
            }
        } message: {
            Text(pinError ? "Incorrect PIN. Try again." : "Enter your parental control PIN to play this item.")
        }
        .fullScreenCover(
            isPresented: Binding(
                get: { viewModel.activePlaybackRequest != nil },
                set: { isPresented in
                    if !isPresented { viewModel.closePlayer() }
                }
            )
        ) {
            PlayerOverlayView(viewModel: viewModel)
        }
        .alert(
            viewModel.activeError?.userTitle ?? "Error",
            isPresented: Binding(
                get: { viewModel.activeError != nil },
                set: { if !$0 { viewModel.activeError = nil } }
            )
        ) {
            Button("OK", role: .cancel) { viewModel.activeError = nil }
        } message: {
            Text(viewModel.activeError?.userMessage ?? "")
        }
    }

    @ViewBuilder
    private func tabContent(for tab: AppTab) -> some View {
        switch tab {
        case .home:
            HomeScreen(
                viewModel: viewModel,
                onAddPlaylist: { showAddSourceSheet = true },
                onOpenSearch: { showSearchSheet = true }
            )
        case .liveTV:
            LiveTVScreen(viewModel: viewModel, onAddPlaylist: { showAddSourceSheet = true })
        case .movies:
            MoviesScreen(viewModel: viewModel)
        case .series:
            SeriesScreen(viewModel: viewModel)
        case .settings:
            SettingsScreen(viewModel: viewModel, onAddPlaylist: { showAddSourceSheet = true })
        }
    }
}
