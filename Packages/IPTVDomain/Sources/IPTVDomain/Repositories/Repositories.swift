import Foundation

/// Secure storage boundary for provider credentials and tokenized M3U URLs.
public protocol CredentialStore: Sendable {
    func saveSecret(_ secret: PlaylistSecret, for reference: PlaylistCredentialReference) async throws
    func loadSecret(for reference: PlaylistCredentialReference) async throws -> PlaylistSecret?
    func deleteSecret(for reference: PlaylistCredentialReference) async throws
}

/// Non-secret user preferences.
public struct AppPreferences: Equatable, Sendable {
    public var defaultPlaylistId: UUID?
    public var seekIncrementSeconds: Int
    public var wifiOnlyDownloads: Bool
    public var autoplayNextEpisode: Bool
    public var epgRefreshIntervalHours: Int

    public init(
        defaultPlaylistId: UUID? = nil,
        seekIncrementSeconds: Int = 10,
        wifiOnlyDownloads: Bool = true,
        autoplayNextEpisode: Bool = true,
        epgRefreshIntervalHours: Int = 24
    ) {
        self.defaultPlaylistId = defaultPlaylistId
        self.seekIncrementSeconds = seekIncrementSeconds
        self.wifiOnlyDownloads = wifiOnlyDownloads
        self.autoplayNextEpisode = autoplayNextEpisode
        self.epgRefreshIntervalHours = epgRefreshIntervalHours
    }
}

public protocol PreferencesStore: Sendable {
    func load() async -> AppPreferences
    func save(_ preferences: AppPreferences) async
}

public protocol PlaylistRepository: Sendable {
    func fetchPlaylists() async throws -> [Playlist]
    func savePlaylist(_ playlist: Playlist) async throws
    func setAllowVodDownloads(_ allowed: Bool, playlistId: UUID) async throws
    func deletePlaylist(id: UUID) async throws
}

public protocol CatalogueRepository: Sendable {
    func replaceCatalogue(
        playlistId: UUID,
        categories: [Category],
        channels: [Channel],
        movies: [Movie],
        series: [Series]
    ) async throws

    func fetchCategories(playlistId: UUID, type: ContentType) async throws -> [Category]
    func fetchChannels(playlistId: UUID, categoryId: String?, query: String?) async throws -> [Channel]
    func fetchMovies(playlistId: UUID, categoryId: String?, query: String?) async throws -> [Movie]
    func fetchSeries(playlistId: UUID, categoryId: String?, query: String?) async throws -> [Series]
    func replaceEpisodes(seriesId: String, episodes: [Episode]) async throws
    func fetchEpisodes(seriesId: String) async throws -> [Episode]
}

public protocol UserActivityRepository: Sendable {
    func toggleFavorite(playlistId: UUID, contentType: ContentType, contentId: String) async throws -> Bool
    func fetchFavorites(playlistId: UUID) async throws -> [Favorite]
    func saveWatchProgress(_ progress: WatchProgress) async throws
    func fetchWatchProgress(contentId: String) async throws -> WatchProgress?
    func fetchAllWatchProgress() async throws -> [WatchProgress]
    func recordHistory(_ entry: PlaybackHistoryEntry) async throws
    func fetchHistory(limit: Int) async throws -> [PlaybackHistoryEntry]
    func clearHistory() async throws
}

public protocol EPGRepository: Sendable {
    func replaceEPG(playlistId: UUID, channels: [EPGChannel], programs: [EPGProgram]) async throws
    func fetchCurrentAndNextPrograms(playlistId: UUID, channelId: String, at date: Date) async throws -> (current: EPGProgram?, next: EPGProgram?)
}

public protocol DownloadRepository: Sendable {
    func fetchDownloads() async throws -> [DownloadItem]
    func upsertDownload(_ item: DownloadItem) async throws
    func deleteDownload(id: UUID) async throws
}
