import Foundation
import Observation
import IPTVCore
import IPTVDomain
import IPTVData
import IPTVPlayback

/// Coordinates playlist onboarding, catalogue loading, EPG, favorites, downloads, and playback state.
@MainActor
@Observable
public final class AppCoordinatorViewModel {
    public private(set) var playlists: [Playlist] = []
    public var selectedPlaylistId: UUID?

    public private(set) var liveCategories: [IPTVDomain.Category] = []
    public private(set) var movieCategories: [IPTVDomain.Category] = []
    public private(set) var seriesCategories: [IPTVDomain.Category] = []

    public private(set) var channels: [Channel] = []
    public private(set) var movies: [Movie] = []
    public private(set) var seriesList: [Series] = []
    public private(set) var favoriteIds: Set<String> = []
    public private(set) var watchProgressByContentId: [String: WatchProgress] = [:]
    public private(set) var historyEntries: [PlaybackHistoryEntry] = []
    public private(set) var downloads: [DownloadItem] = []

    public private(set) var isBusy = false
    public var activeError: AppError?
    public var statusBanner: String?

    public var activePlaybackRequest: PlaybackRequest?
    public var pendingLockedPlaybackRequest: PlaybackRequest?
    public var preferences = AppPreferences()
    public private(set) var lockedCategories: Set<String> = []
    public private(set) var isParentalPinSet = false
    public private(set) var currentProgramByChannelId: [String: String] = [:]

    public let playerEngine: AVPlayerEngine
    public let parentalControlService: ParentalControlService

    private let playlistRepository: any PlaylistRepository
    private let catalogueRepository: any CatalogueRepository
    private let userActivityRepository: any UserActivityRepository
    private let epgRepository: any EPGRepository
    private let downloadRepository: any DownloadRepository
    private let credentialStore: any CredentialStore
    private let preferencesStore: any PreferencesStore
    private let m3uImporter: M3uPlaylistImporter
    private let xtreamImporter: XtreamPlaylistImporter
    private let epgSyncService: EPGSyncService
    private let downloadCoordinator: VodDownloadCoordinator

    public init(
        playlistRepository: any PlaylistRepository,
        catalogueRepository: any CatalogueRepository,
        userActivityRepository: any UserActivityRepository,
        epgRepository: any EPGRepository,
        downloadRepository: any DownloadRepository,
        credentialStore: any CredentialStore,
        preferencesStore: any PreferencesStore,
        m3uImporter: M3uPlaylistImporter,
        xtreamImporter: XtreamPlaylistImporter,
        epgSyncService: EPGSyncService,
        downloadCoordinator: VodDownloadCoordinator,
        playerEngine: AVPlayerEngine,
        parentalControlService: ParentalControlService = ParentalControlService()
    ) {
        self.playlistRepository = playlistRepository
        self.catalogueRepository = catalogueRepository
        self.userActivityRepository = userActivityRepository
        self.epgRepository = epgRepository
        self.downloadRepository = downloadRepository
        self.credentialStore = credentialStore
        self.preferencesStore = preferencesStore
        self.m3uImporter = m3uImporter
        self.xtreamImporter = xtreamImporter
        self.epgSyncService = epgSyncService
        self.downloadCoordinator = downloadCoordinator
        self.playerEngine = playerEngine
        self.parentalControlService = parentalControlService
    }

    public var selectedPlaylist: Playlist? {
        playlists.first(where: { $0.id == selectedPlaylistId }) ?? playlists.first
    }

    public func bootstrap() async {
        preferences = await preferencesStore.load()
        lockedCategories = await parentalControlService.lockedCategories()
        isParentalPinSet = await parentalControlService.isPinConfigured()
        await reloadAll()
    }

    public func reloadAll() async {
        do {
            playlists = try await playlistRepository.fetchPlaylists()
            if selectedPlaylistId == nil || !playlists.contains(where: { $0.id == selectedPlaylistId }) {
                selectedPlaylistId = preferences.defaultPlaylistId ?? playlists.first?.id
            }
            if let active = selectedPlaylist {
                await loadCatalogue(for: active.id)
            } else {
                clearInMemoryCatalogue()
            }
            downloads = try await downloadRepository.fetchDownloads()
            historyEntries = try await userActivityRepository.fetchHistory(limit: 30)
            let allProgress = try await userActivityRepository.fetchAllWatchProgress()
            watchProgressByContentId = Dictionary(uniqueKeysWithValues: allProgress.map { ($0.contentId, $0) })
        } catch let appErr as AppError {
            activeError = appErr
        } catch {
            activeError = .unknown(LogRedactor.redact(message: error.localizedDescription))
        }
    }

    public func selectPlaylist(_ playlist: Playlist) async {
        selectedPlaylistId = playlist.id
        preferences.defaultPlaylistId = playlist.id
        await preferencesStore.save(preferences)
        await loadCatalogue(for: playlist.id)
    }

    public func loadCatalogue(for playlistId: UUID) async {
        do {
            async let liveCats = catalogueRepository.fetchCategories(playlistId: playlistId, type: .live)
            async let movCats = catalogueRepository.fetchCategories(playlistId: playlistId, type: .movie)
            async let serCats = catalogueRepository.fetchCategories(playlistId: playlistId, type: .series)
            async let chs = catalogueRepository.fetchChannels(playlistId: playlistId, categoryId: nil, query: nil)
            async let movs = catalogueRepository.fetchMovies(playlistId: playlistId, categoryId: nil, query: nil)
            async let sers = catalogueRepository.fetchSeries(playlistId: playlistId, categoryId: nil, query: nil)
            async let favs = userActivityRepository.fetchFavorites(playlistId: playlistId)

            liveCategories = try await liveCats
            movieCategories = try await movCats
            seriesCategories = try await serCats
            channels = try await chs
            movies = try await movs
            seriesList = try await sers
            favoriteIds = Set(try await favs.map(\.contentId))
        } catch let appErr as AppError {
            activeError = appErr
        } catch {
            activeError = .unknown(LogRedactor.redact(message: error.localizedDescription))
        }
    }

    // MARK: - Playlist Import & Management

    public func importM3UURL(displayName: String, rawURL: String, allowInsecureHTTP: Bool) async throws {
        isBusy = true
        defer { isBusy = false }
        let result = try await m3uImporter.importFromURL(
            displayName: displayName,
            rawURL: rawURL,
            allowInsecureHTTP: allowInsecureHTTP
        )
        selectedPlaylistId = result.playlist.id
        statusBanner = "Imported \(result.channelCount) channels."
        await reloadAll()
    }

    public func importLocalM3U(displayName: String, filename: String, data: Data) async throws {
        isBusy = true
        defer { isBusy = false }
        let result = try await m3uImporter.importFromLocalData(
            displayName: displayName,
            filename: filename,
            data: data
        )
        selectedPlaylistId = result.playlist.id
        statusBanner = "Imported \(result.channelCount) channels from \(filename)."
        await reloadAll()
    }

    public func importXtream(
        displayName: String,
        serverURL: String,
        username: String,
        password: String,
        allowInsecureHTTP: Bool
    ) async throws {
        isBusy = true
        defer { isBusy = false }
        let summary = try await xtreamImporter.importAccount(
            displayName: displayName,
            rawServerURL: serverURL,
            username: username,
            password: password,
            allowInsecureHTTP: allowInsecureHTTP
        )
        selectedPlaylistId = summary.playlist.id
        statusBanner = "Connected: \(summary.channelCount) channels, \(summary.movieCount) movies, \(summary.seriesCount) series."
        await reloadAll()
    }

    public func refreshPlaylist(_ playlist: Playlist) async {
        isBusy = true
        defer { isBusy = false }
        do {
            switch playlist.sourceType {
            case .m3uURL:
                let res = try await m3uImporter.refresh(playlist: playlist)
                statusBanner = "Refreshed \(res.channelCount) channels."
            case .xtream:
                let res = try await xtreamImporter.refresh(playlist: playlist)
                statusBanner = "Refreshed \(res.channelCount) channels, \(res.movieCount) movies."
            case .m3uLocal:
                statusBanner = "Local file playlists are updated by re-importing the file."
            }
            await reloadAll()
        } catch let appErr as AppError {
            activeError = appErr
        } catch {
            activeError = .unknown(LogRedactor.redact(message: error.localizedDescription))
        }
    }

    public func setAllowVodDownloads(_ allowed: Bool, for playlist: Playlist) async {
        do {
            try await playlistRepository.setAllowVodDownloads(allowed, playlistId: playlist.id)
            await reloadAll()
        } catch {
            activeError = .storageError("Could not update download authorization.")
        }
    }

    public func deletePlaylist(_ playlist: Playlist) async {
        do {
            try await credentialStore.deleteSecret(for: playlist.credentialRef)
            try await playlistRepository.deletePlaylist(id: playlist.id)
            await reloadAll()
        } catch {
            activeError = .storageError("Could not delete playlist.")
        }
    }

    // MARK: - Series, EPG & Favorites

    public func loadEpisodes(for series: Series) async throws -> [Episode] {
        let cached = try await catalogueRepository.fetchEpisodes(seriesId: series.id)
        if !cached.isEmpty { return cached }
        guard let playlist = playlists.first(where: { $0.id == series.playlistId }),
              playlist.sourceType == .xtream else {
            return []
        }
        return try await xtreamImporter.fetchAndStoreSeriesEpisodes(playlist: playlist, series: series)
    }

    public func syncEPGForSelectedPlaylist() async {
        guard let playlist = selectedPlaylist else { return }
        do {
            let res = try await epgSyncService.syncEPG(for: playlist)
            statusBanner = "EPG updated: \(res.programCount) programs."
            await refreshNowPlayingEPG()
        } catch let appErr as AppError {
            activeError = appErr
        } catch {
            activeError = .epgUnavailable
        }
    }

    public func refreshNowPlayingEPG() async {
        var map: [String: String] = [:]
        for channel in channels.prefix(200) {
            let programs = await nowAndNext(for: channel)
            if let current = programs.current {
                map[channel.id] = current.title
            }
        }
        currentProgramByChannelId = map
    }

    public func nowAndNext(for channel: Channel) async -> (current: EPGProgram?, next: EPGProgram?) {
        guard let tvgId = channel.tvgId, !tvgId.isEmpty else { return (nil, nil) }
        return (try? await epgRepository.fetchCurrentAndNextPrograms(
            playlistId: channel.playlistId,
            channelId: tvgId,
            at: Date()
        )) ?? (nil, nil)
    }

    public func toggleFavorite(playlistId: UUID, type: ContentType, contentId: String) async {
        do {
            let isFav = try await userActivityRepository.toggleFavorite(
                playlistId: playlistId,
                contentType: type,
                contentId: contentId
            )
            if isFav {
                favoriteIds.insert(contentId)
            } else {
                favoriteIds.remove(contentId)
            }
        } catch {
            activeError = .storageError("Could not update favorite.")
        }
    }

    // MARK: - Playback & Progress

    public func playChannel(_ channel: Channel) {
        let req = PlaybackRequest(
            playlistId: channel.playlistId,
            contentId: channel.id,
            contentType: .live,
            title: channel.name,
            subtitle: channel.categoryName,
            streamURL: channel.streamURL
        )
        startPlayback(req, categoryName: channel.categoryName)
    }

    public func playMovie(_ movie: Movie, resumeFromSaved: Bool = true) {
        let savedPos = resumeFromSaved ? watchProgressByContentId[movie.id]?.positionSeconds : nil
        let req = PlaybackRequest(
            playlistId: movie.playlistId,
            contentId: movie.id,
            contentType: .movie,
            title: movie.name,
            subtitle: movie.genre ?? movie.categoryName,
            streamURL: movie.streamURL,
            resumePositionSeconds: savedPos
        )
        startPlayback(req, categoryName: movie.categoryName)
    }

    public func playEpisode(_ episode: Episode, series: Series) {
        let savedPos = watchProgressByContentId[episode.id]?.positionSeconds
        let req = PlaybackRequest(
            playlistId: series.playlistId,
            contentId: episode.id,
            contentType: .series,
            title: "\(series.name) • S\(episode.seasonNumber)E\(episode.episodeNumber)",
            subtitle: episode.title,
            streamURL: episode.streamURL,
            resumePositionSeconds: savedPos
        )
        startPlayback(req, categoryName: series.categoryName)
    }

    public func playOfflineDownload(_ item: DownloadItem) {
        guard let path = item.localFilePath else { return }
        let fileURL = URL(fileURLWithPath: path)
        let req = PlaybackRequest(
            playlistId: item.playlistId,
            contentId: item.contentId,
            contentType: .movie,
            title: item.title,
            subtitle: "Offline Library",
            streamURL: fileURL,
            resumePositionSeconds: watchProgressByContentId[item.contentId]?.positionSeconds
        )
        startPlayback(req)
    }

    private func startPlayback(_ request: PlaybackRequest, categoryName: String? = nil) {
        if isParentalPinSet, let categoryName, lockedCategories.contains(categoryName) {
            pendingLockedPlaybackRequest = request
            return
        }
        activePlaybackRequest = request
        playerEngine.play(request: request)
        Task {
            try? await userActivityRepository.recordHistory(
                PlaybackHistoryEntry(
                    playlistId: request.playlistId,
                    contentType: request.contentType,
                    contentId: request.contentId,
                    title: request.title
                )
            )
            historyEntries = (try? await userActivityRepository.fetchHistory(limit: 30)) ?? historyEntries
        }
    }

    public func unlockAndPlayPending(pin: String) async -> Bool {
        guard let pending = pendingLockedPlaybackRequest else { return false }
        let ok = await parentalControlService.verifyPin(pin)
        if ok {
            pendingLockedPlaybackRequest = nil
            startPlayback(pending, categoryName: nil)
        }
        return ok
    }

    public func setParentalPin(_ pin: String) async -> Bool {
        let ok = await parentalControlService.setPin(pin)
        isParentalPinSet = await parentalControlService.isPinConfigured()
        return ok
    }

    public func toggleCategoryLock(_ categoryName: String) async {
        let currentlyLocked = lockedCategories.contains(categoryName)
        await parentalControlService.setCategoryLocked(categoryName, locked: !currentlyLocked)
        lockedCategories = await parentalControlService.lockedCategories()
    }

    public func closePlayer() {
        if let req = activePlaybackRequest, req.contentType != .live {
            let pos = playerEngine.currentTime
            let dur = playerEngine.duration
            if dur > 0 && pos > 5 {
                let progress = WatchProgress(
                    contentId: req.contentId,
                    contentType: req.contentType,
                    positionSeconds: pos,
                    durationSeconds: dur
                )
                watchProgressByContentId[req.contentId] = progress
                Task {
                    try? await userActivityRepository.saveWatchProgress(progress)
                }
            }
        }
        playerEngine.stop()
        activePlaybackRequest = nil
    }

    // MARK: - Downloads & Preferences

    public func enqueueMovieDownload(_ movie: Movie) async {
        guard let playlist = playlists.first(where: { $0.id == movie.playlistId }) else { return }
        do {
            _ = try await downloadCoordinator.enqueue(
                playlist: playlist,
                contentType: .movie,
                contentId: movie.id,
                title: movie.name,
                sourceURL: movie.streamURL
            )
            downloads = try await downloadRepository.fetchDownloads()
            statusBanner = "Queued download: \(movie.name)"
        } catch let appErr as AppError {
            activeError = appErr
        } catch {
            activeError = .storageError("Could not start download.")
        }
    }

    public func pauseDownload(id: UUID) async {
        try? await downloadCoordinator.pause(id: id)
        downloads = (try? await downloadRepository.fetchDownloads()) ?? downloads
    }

    public func resumeDownload(id: UUID) async {
        try? await downloadCoordinator.resume(id: id)
        downloads = (try? await downloadRepository.fetchDownloads()) ?? downloads
    }

    public func deleteDownload(id: UUID) async {
        try? await downloadCoordinator.delete(id: id)
        downloads = (try? await downloadRepository.fetchDownloads()) ?? downloads
    }

    public func updatePreferences(_ updated: AppPreferences) async {
        preferences = updated
        await preferencesStore.save(updated)
    }

    public func clearHistory() async {
        try? await userActivityRepository.clearHistory()
        historyEntries = []
    }

    private func clearInMemoryCatalogue() {
        liveCategories = []
        movieCategories = []
        seriesCategories = []
        channels = []
        movies = []
        seriesList = []
        favoriteIds = []
    }
}
