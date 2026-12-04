import SwiftUI
import UniformTypeIdentifiers
import IPTVCore
import IPTVDomain

public struct HomeScreen: View {
    @Bindable var viewModel: AppCoordinatorViewModel
    let onAddPlaylist: () -> Void
    let onOpenSearch: () -> Void

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: IPTVTheme.Spacing.lg) {
                playlistHeaderCard

                if viewModel.playlists.isEmpty {
                    IPTVEmptyStateView(
                        systemImage: "play.tv",
                        title: "Welcome to Simple IPTV",
                        message: "Connect an M3U/M3U8 playlist or Xtream Codes account you are authorized to access.",
                        actionTitle: "Add Playlist",
                        action: onAddPlaylist
                    )
                } else {
                    if !continueWatchingMovies.isEmpty {
                        sectionHeader("Continue Watching")
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: IPTVTheme.Spacing.sm) {
                                ForEach(continueWatchingMovies) { movie in
                                    Button {
                                        viewModel.playMovie(movie, resumeFromSaved: true)
                                    } label: {
                                        IPTVPosterCard(
                                            title: movie.name,
                                            subtitle: "Resume",
                                            badgeText: "VOD"
                                        )
                                        .frame(width: 120)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    if !favoriteChannels.isEmpty {
                        sectionHeader("Favorite Channels")
                        VStack(spacing: IPTVTheme.Spacing.xs) {
                            ForEach(favoriteChannels) { channel in
                                Button {
                                    viewModel.playChannel(channel)
                                } label: {
                                    IPTVChannelRow(
                                        number: channel.number,
                                        name: channel.name,
                                        category: channel.categoryName,
                                        isFavorite: true
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if !viewModel.channels.isEmpty {
                        sectionHeader("Quick Live Channels")
                        VStack(spacing: IPTVTheme.Spacing.xs) {
                            ForEach(viewModel.channels.prefix(6)) { channel in
                                Button {
                                    viewModel.playChannel(channel)
                                } label: {
                                    IPTVChannelRow(
                                        number: channel.number,
                                        name: channel.name,
                                        category: channel.categoryName,
                                        isFavorite: viewModel.favoriteIds.contains(channel.id)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .padding(IPTVTheme.Spacing.md)
        }
        .background(IPTVTheme.Colors.background.ignoresSafeArea())
        .navigationTitle("Home")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(action: onOpenSearch) {
                    Image(systemName: "magnifyingglass")
                }
                .accessibilityLabel("Search Catalogue")
            }
        }
    }

    private var playlistHeaderCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(viewModel.selectedPlaylist?.displayName ?? "No Active Playlist")
                    .font(.headline)
                    .foregroundStyle(IPTVTheme.Colors.textPrimary)
                if let banner = viewModel.statusBanner {
                    Text(banner)
                        .font(.caption)
                        .foregroundStyle(IPTVTheme.Colors.accent)
                } else {
                    Text("\(viewModel.channels.count) channels • \(viewModel.movies.count) movies • \(viewModel.seriesList.count) series")
                        .font(.caption)
                        .foregroundStyle(IPTVTheme.Colors.textSecondary)
                }
            }
            Spacer()
            Button("Add Source", action: onAddPlaylist)
                .buttonStyle(.borderedProminent)
                .tint(IPTVTheme.Colors.accent)
        }
        .padding(IPTVTheme.Spacing.md)
        .background(IPTVTheme.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: IPTVTheme.Radius.md, style: .continuous))
    }

    private var favoriteChannels: [Channel] {
        viewModel.channels.filter { viewModel.favoriteIds.contains($0.id) }
    }

    private var continueWatchingMovies: [Movie] {
        viewModel.movies.filter { movie in
            if let prog = viewModel.watchProgressByContentId[movie.id] {
                return prog.positionSeconds > 5 && prog.progressFraction < 0.95
            }
            return false
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.title3.weight(.semibold))
            .foregroundStyle(IPTVTheme.Colors.textPrimary)
    }
}

public struct LiveTVScreen: View {
    @Bindable var viewModel: AppCoordinatorViewModel
    let onAddPlaylist: () -> Void

    @State private var selectedCategory = "All"
    @State private var searchText = ""

    private var categoryNames: [String] {
        ["All"] + viewModel.liveCategories.map(\.name)
    }

    private var filteredChannels: [Channel] {
        viewModel.channels.filter { channel in
            let matchesCategory = selectedCategory == "All" || channel.categoryName == selectedCategory
            let matchesSearch = searchText.isEmpty || channel.name.localizedCaseInsensitiveContains(searchText)
            return matchesCategory && matchesSearch
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            if !viewModel.liveCategories.isEmpty {
                IPTVCategoryChipBar(categories: categoryNames, selected: $selectedCategory)
            }

            if viewModel.channels.isEmpty {
                IPTVEmptyStateView(
                    systemImage: "tv.slash",
                    title: "No Live Channels",
                    message: "Add or refresh an M3U or Xtream playlist to browse live channels.",
                    actionTitle: "Add Playlist",
                    action: onAddPlaylist
                )
            } else if filteredChannels.isEmpty {
                IPTVEmptyStateView(
                    systemImage: "magnifyingglass",
                    title: "No Matching Channels",
                    message: "Try another category or search term."
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: IPTVTheme.Spacing.xs) {
                        ForEach(filteredChannels) { channel in
                            Button {
                                viewModel.playChannel(channel)
                            } label: {
                                IPTVChannelRow(
                                    number: channel.number,
                                    name: channel.name,
                                    category: channel.categoryName,
                                    currentProgram: viewModel.currentProgramByChannelId[channel.id],
                                    isFavorite: viewModel.favoriteIds.contains(channel.id)
                                )
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button {
                                    Task {
                                        await viewModel.toggleFavorite(
                                            playlistId: channel.playlistId,
                                            type: .live,
                                            contentId: channel.id
                                        )
                                    }
                                } label: {
                                    Label(
                                        viewModel.favoriteIds.contains(channel.id) ? "Remove Favorite" : "Add to Favorites",
                                        systemImage: viewModel.favoriteIds.contains(channel.id) ? "star.slash" : "star"
                                    )
                                }
                            }
                        }
                    }
                    .padding(IPTVTheme.Spacing.md)
                }
            }
        }
        .background(IPTVTheme.Colors.background.ignoresSafeArea())
        .navigationTitle("Live TV")
        .searchable(text: $searchText, prompt: "Search channels")
        .toolbar {
            if viewModel.selectedPlaylist?.epgURL != nil {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task { await viewModel.syncEPGForSelectedPlaylist() }
                    } label: {
                        Image(systemName: "calendar.badge.clock")
                    }
                    .accessibilityLabel("Sync TV Guide")
                }
            }
        }
    }
}

public struct MoviesScreen: View {
    @Bindable var viewModel: AppCoordinatorViewModel
    @State private var selectedCategory = "All"
    @State private var searchText = ""
    @State private var selectedMovie: Movie?

    private var categoryNames: [String] {
        ["All"] + viewModel.movieCategories.map(\.name)
    }

    private var filteredMovies: [Movie] {
        viewModel.movies.filter { movie in
            let matchesCategory = selectedCategory == "All" || movie.categoryName == selectedCategory
            let matchesSearch = searchText.isEmpty || movie.name.localizedCaseInsensitiveContains(searchText)
            return matchesCategory && matchesSearch
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            if !viewModel.movieCategories.isEmpty {
                IPTVCategoryChipBar(categories: categoryNames, selected: $selectedCategory)
            }

            if filteredMovies.isEmpty {
                IPTVEmptyStateView(
                    systemImage: "film",
                    title: "No Movies Found",
                    message: "Movies from your connected Xtream playlists will appear here."
                )
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: IPTVTheme.Spacing.sm)], spacing: IPTVTheme.Spacing.md) {
                        ForEach(filteredMovies) { movie in
                            Button {
                                selectedMovie = movie
                            } label: {
                                IPTVPosterCard(title: movie.name, subtitle: movie.year ?? movie.genre)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(IPTVTheme.Spacing.md)
                }
            }
        }
        .background(IPTVTheme.Colors.background.ignoresSafeArea())
        .navigationTitle("Movies")
        .searchable(text: $searchText, prompt: "Search movies")
        .toolbar {
            if let playlist = viewModel.selectedPlaylist {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task { await viewModel.refreshPlaylist(playlist) }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .accessibilityLabel("Refresh Movies")
                }
            }
        }
        .sheet(item: $selectedMovie) { movie in
            MovieDetailSheet(movie: movie, viewModel: viewModel)
        }
    }
}

private struct MovieDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let movie: Movie
    @Bindable var viewModel: AppCoordinatorViewModel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: IPTVTheme.Spacing.md) {
                    Text(movie.name)
                        .font(.title2.bold())
                    if let genre = movie.genre ?? movie.year {
                        Text(genre)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    if let plot = movie.plot, !plot.isEmpty {
                        Text(plot)
                            .font(.body)
                    }

                    HStack(spacing: IPTVTheme.Spacing.sm) {
                        Button {
                            dismiss()
                            viewModel.playMovie(movie, resumeFromSaved: true)
                        } label: {
                            Label(
                                viewModel.watchProgressByContentId[movie.id] != nil ? "Resume" : "Play",
                                systemImage: "play.fill"
                            )
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(IPTVTheme.Colors.accent)
                    }
                }
                .padding()
            }
            .navigationTitle("Movie Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

public struct SeriesScreen: View {
    @Bindable var viewModel: AppCoordinatorViewModel
    @State private var searchText = ""
    @State private var selectedSeries: Series?

    private var filteredSeries: [Series] {
        viewModel.seriesList.filter { item in
            searchText.isEmpty || item.name.localizedCaseInsensitiveContains(searchText)
        }
    }

    public var body: some View {
        Group {
            if filteredSeries.isEmpty {
                IPTVEmptyStateView(
                    systemImage: "play.rectangle.on.rectangle",
                    title: "No Series Found",
                    message: "Series from your connected Xtream playlists will appear here."
                )
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: IPTVTheme.Spacing.sm)], spacing: IPTVTheme.Spacing.md) {
                        ForEach(filteredSeries) { item in
                            Button {
                                selectedSeries = item
                            } label: {
                                IPTVPosterCard(title: item.name, subtitle: item.year, badgeText: "SERIES")
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(IPTVTheme.Spacing.md)
                }
            }
        }
        .background(IPTVTheme.Colors.background.ignoresSafeArea())
        .navigationTitle("Series")
        .searchable(text: $searchText, prompt: "Search series")
        .toolbar {
            if let playlist = viewModel.selectedPlaylist {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task { await viewModel.refreshPlaylist(playlist) }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .accessibilityLabel("Refresh Series")
                }
            }
        }
        .sheet(item: $selectedSeries) { series in
            SeriesDetailSheet(series: series, viewModel: viewModel)
        }
    }
}

private struct SeriesDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let series: Series
    @Bindable var viewModel: AppCoordinatorViewModel
    @State private var episodes: [Episode] = []
    @State private var isLoading = true
    @State private var loadError: String?

    var body: some View {
        NavigationStack {
            List {
                if let plot = series.plot, !plot.isEmpty {
                    Section("Overview") {
                        Text(plot).font(.subheadline)
                    }
                }

                Section("Episodes") {
                    if isLoading {
                        ProgressView("Loading episodes…")
                    } else if let loadError {
                        Text(loadError).foregroundStyle(.red)
                    } else if episodes.isEmpty {
                        Text("No episodes available.").foregroundStyle(.secondary)
                    } else {
                        ForEach(episodes) { ep in
                            Button {
                                dismiss()
                                viewModel.playEpisode(ep, series: series)
                            } label: {
                                HStack {
                                    Text("S\(ep.seasonNumber)E\(ep.episodeNumber)")
                                        .font(.caption.monospacedDigit().weight(.semibold))
                                        .foregroundStyle(IPTVTheme.Colors.accent)
                                    Text(ep.title)
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    Image(systemName: "play.circle")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle(series.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .task {
                do {
                    episodes = try await viewModel.loadEpisodes(for: series)
                } catch {
                    loadError = "Could not load episodes."
                }
                isLoading = false
            }
        }
    }
}

public struct SettingsScreen: View {
    @Bindable var viewModel: AppCoordinatorViewModel
    let onAddPlaylist: () -> Void
    @State private var editingPlaylist: Playlist?

    public var body: some View {
        Form {
            Section("Playlists") {
                ForEach(viewModel.playlists) { playlist in
                    HStack {
                        Button {
                            Task { await viewModel.selectPlaylist(playlist) }
                        } label: {
                            HStack {
                                Text(playlist.displayName)
                                    .fontWeight(playlist.id == viewModel.selectedPlaylist?.id ? .semibold : .regular)
                                if playlist.id == viewModel.selectedPlaylist?.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(IPTVTheme.Colors.accent)
                                }
                            }
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Button {
                            editingPlaylist = playlist
                        } label: {
                            Image(systemName: "pencil")
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Edit \(playlist.displayName)")

                        Button {
                            Task { await viewModel.refreshPlaylist(playlist) }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Refresh \(playlist.displayName)")
                    }
                    .swipeActions {
                        Button("Edit") {
                            editingPlaylist = playlist
                        }
                        .tint(IPTVTheme.Colors.accent)
                        Button("Delete", role: .destructive) {
                            Task { await viewModel.deletePlaylist(playlist) }
                        }
                    }
                }

                Button("Add Playlist Source", action: onAddPlaylist)
            }

            Section("Playback Preferences") {
                Picker(
                    "Seek Interval",
                    selection: Binding(
                        get: { viewModel.preferences.seekIncrementSeconds },
                        set: { newVal in
                            var updated = viewModel.preferences
                            updated.seekIncrementSeconds = newVal
                            Task { await viewModel.updatePreferences(updated) }
                        }
                    )
                ) {
                    Text("10 seconds").tag(10)
                    Text("30 seconds").tag(30)
                    Text("60 seconds").tag(60)
                }

                Button("Clear Playback History", role: .destructive) {
                    Task { await viewModel.clearHistory() }
                }
            }

            Section("About") {
                LabeledContent("App", value: "Simple IPTV")
                LabeledContent("Version", value: "0.1.0")
            }
        }
        .scrollContentBackground(.hidden)
        .background(IPTVTheme.Colors.background.ignoresSafeArea())
        .navigationTitle("Settings")
        .sheet(item: $editingPlaylist) { playlist in
            EditPlaylistSheet(playlist: playlist, viewModel: viewModel)
        }
    }
}

private struct EditPlaylistSheet: View {
    let playlist: Playlist
    @Bindable var viewModel: AppCoordinatorViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var displayName: String
    @State private var urlText = ""
    @State private var username = ""
    @State private var password = ""
    @State private var isLoadingSecret = true

    init(playlist: Playlist, viewModel: AppCoordinatorViewModel) {
        self.playlist = playlist
        self.viewModel = viewModel
        _displayName = State(initialValue: playlist.displayName)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Playlist") {
                    TextField("Display Name", text: $displayName)
                    if playlist.sourceType == .m3uURL {
                        TextField("Playlist URL (https:// or http://)", text: $urlText)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    } else if playlist.sourceType == .xtream {
                        TextField("Server URL (https:// or http://)", text: $urlText)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        TextField("Username", text: $username)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        SecureField("Password", text: $password)
                    }
                }
            }
            .navigationTitle("Edit Playlist")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task {
                            let ok = await viewModel.updatePlaylist(
                                playlist,
                                displayName: displayName,
                                sourceURLString: urlText,
                                username: username,
                                password: password
                            )
                            if ok {
                                dismiss()
                            }
                        }
                    }
                    .disabled(isLoadingSecret || viewModel.isBusy || displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .task {
                if let secret = await viewModel.loadPlaylistSecret(for: playlist) {
                    switch secret {
                    case .m3uURL(let url):
                        urlText = url.absoluteString
                    case .xtream(let serverURL, let user, let pass):
                        urlText = serverURL.absoluteString
                        username = user
                        password = pass
                    case .m3uLocal:
                        break
                    }
                }
                isLoadingSecret = false
            }
        }
    }
}

/// Strictly exposes only M3U (URL / Local File) and Xtream Codes API, with HTTP security confirmation.
public struct AddSourceSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: AppCoordinatorViewModel

    @State private var selectedSource: PlaylistSourceType = .m3uURL
    @State private var displayName = ""
    @State private var urlString = ""
    @State private var username = ""
    @State private var password = ""
    @State private var showFileImporter = false
    @State private var showHTTPConfirmation = false
    @State private var localError: String?

    public init(viewModel: AppCoordinatorViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Source Type") {
                    Picker("Source", selection: $selectedSource) {
                        Text("M3U URL").tag(PlaylistSourceType.m3uURL)
                        Text("Local M3U File").tag(PlaylistSourceType.m3uLocal)
                        Text("Xtream Codes").tag(PlaylistSourceType.xtream)
                    }
                    .pickerStyle(.segmented)
                }

                Section("Details") {
                    TextField("Playlist Name", text: $displayName)
                    if selectedSource == .m3uURL || selectedSource == .xtream {
                        TextField(selectedSource == .xtream ? "Server URL" : "M3U / M3U8 URL", text: $urlString)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                    if selectedSource == .xtream {
                        TextField("Username", text: $username)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        SecureField("Password", text: $password)
                    }
                    if selectedSource == .m3uLocal {
                        Button("Choose .m3u or .m3u8 File") {
                            showFileImporter = true
                        }
                    }
                }

                if let localError {
                    Section {
                        Text(localError)
                            .foregroundStyle(.red)
                            .font(.footnote)
                    }
                }

                Section {
                    Text("Simple IPTV is a media player only. Connect playlists and credentials you are authorized to access.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Add Playlist")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                if selectedSource != .m3uLocal {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(viewModel.isBusy ? "Connecting…" : "Connect") {
                            Task { await submit(allowInsecureHTTP: false) }
                        }
                        .disabled(viewModel.isBusy || urlString.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [
                    UTType(filenameExtension: "m3u") ?? .plainText,
                    UTType(filenameExtension: "m3u8") ?? .plainText
                ]
            ) { result in
                Task { await handleFileImport(result) }
            }
            .alert("Unencrypted HTTP Connection", isPresented: $showHTTPConfirmation) {
                Button("Cancel", role: .cancel) {}
                Button("Allow HTTP") {
                    Task { await submit(allowInsecureHTTP: true) }
                }
            } message: {
                Text("This URL uses unencrypted HTTP. Credentials and stream metadata may be visible on the network. Continue anyway?")
            }
        }
    }

    private func submit(allowInsecureHTTP: Bool) async {
        localError = nil
        do {
            switch selectedSource {
            case .m3uURL:
                try await viewModel.importM3UURL(
                    displayName: displayName,
                    rawURL: urlString,
                    allowInsecureHTTP: allowInsecureHTTP
                )
                dismiss()
            case .xtream:
                try await viewModel.importXtream(
                    displayName: displayName,
                    serverURL: urlString,
                    username: username,
                    password: password,
                    allowInsecureHTTP: allowInsecureHTTP
                )
                dismiss()
            case .m3uLocal:
                break
            }
        } catch AppError.insecureHTTPRequiresConfirmation {
            showHTTPConfirmation = true
        } catch let appErr as AppError {
            localError = appErr.userMessage
        } catch {
            localError = LogRedactor.redact(message: error.localizedDescription)
        }
    }

    private func handleFileImport(_ result: Result<URL, Error>) async {
        localError = nil
        do {
            let fileURL = try result.get()
            let accessed = fileURL.startAccessingSecurityScopedResource()
            defer {
                if accessed { fileURL.stopAccessingSecurityScopedResource() }
            }
            let data = try Data(contentsOf: fileURL)
            try await viewModel.importLocalM3U(
                displayName: displayName,
                filename: fileURL.lastPathComponent,
                data: data
            )
            dismiss()
        } catch let appErr as AppError {
            localError = appErr.userMessage
        } catch {
            localError = "Could not import local playlist file."
        }
    }
}
