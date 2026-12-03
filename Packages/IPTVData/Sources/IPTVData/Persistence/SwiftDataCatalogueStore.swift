import Foundation
import SwiftData
import IPTVDomain

/// Background SwiftData actor handling all catalogue, playlist, EPG, activity, and download persistence off the main actor.
@ModelActor
public actor SwiftDataCatalogueStore:
    PlaylistRepository,
    CatalogueRepository,
    UserActivityRepository,
    EPGRepository,
    DownloadRepository
{
    public static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(versionedSchema: SimpleIPTVSchemaV1.self)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        return try ModelContainer(
            for: schema,
            migrationPlan: SimpleIPTVMigrationPlan.self,
            configurations: [config]
        )
    }

    // MARK: - PlaylistRepository

    public func fetchPlaylists() async throws -> [Playlist] {
        let descriptor = FetchDescriptor<PlaylistEntity>(sortBy: [SortDescriptor(\.createdAt)])
        return try modelContext.fetch(descriptor).map { $0.toDomain() }
    }

    public func savePlaylist(_ playlist: Playlist) async throws {
        let targetId = playlist.id
        let descriptor = FetchDescriptor<PlaylistEntity>(predicate: #Predicate { $0.id == targetId })
        if let existing = try modelContext.fetch(descriptor).first {
            existing.displayName = playlist.displayName
            existing.sourceTypeRaw = playlist.sourceType.rawValue
            existing.credentialRefKey = playlist.credentialRef.key
            existing.epgURLString = playlist.epgURL?.absoluteString
            existing.allowVodDownloads = playlist.allowVodDownloads
            existing.statusRaw = playlist.status.rawValue
            existing.lastRefreshAt = playlist.lastRefreshAt
            existing.updatedAt = playlist.updatedAt
        } else {
            let entity = PlaylistEntity(
                id: playlist.id,
                displayName: playlist.displayName,
                sourceTypeRaw: playlist.sourceType.rawValue,
                credentialRefKey: playlist.credentialRef.key,
                epgURLString: playlist.epgURL?.absoluteString,
                allowVodDownloads: playlist.allowVodDownloads,
                statusRaw: playlist.status.rawValue,
                lastRefreshAt: playlist.lastRefreshAt,
                createdAt: playlist.createdAt,
                updatedAt: playlist.updatedAt
            )
            modelContext.insert(entity)
        }
        try modelContext.save()
    }

    public func setAllowVodDownloads(_ allowed: Bool, playlistId: UUID) async throws {
        let descriptor = FetchDescriptor<PlaylistEntity>(predicate: #Predicate { $0.id == playlistId })
        if let existing = try modelContext.fetch(descriptor).first {
            existing.allowVodDownloads = allowed
            existing.updatedAt = Date()
            try modelContext.save()
        }
    }

    public func deletePlaylist(id: UUID) async throws {
        try modelContext.delete(model: PlaylistEntity.self, where: #Predicate { $0.id == id })
        try modelContext.delete(model: CategoryEntity.self, where: #Predicate { $0.playlistId == id })
        try modelContext.delete(model: ChannelEntity.self, where: #Predicate { $0.playlistId == id })
        try modelContext.delete(model: MovieEntity.self, where: #Predicate { $0.playlistId == id })
        try modelContext.delete(model: SeriesEntity.self, where: #Predicate { $0.playlistId == id })
        try modelContext.delete(model: EPGChannelEntity.self, where: #Predicate { $0.playlistId == id })
        try modelContext.delete(model: EPGProgramEntity.self, where: #Predicate { $0.playlistId == id })
        try modelContext.delete(model: FavoriteEntity.self, where: #Predicate { $0.playlistId == id })
        try modelContext.delete(model: PlaybackHistoryEntity.self, where: #Predicate { $0.playlistId == id })
        try modelContext.save()
    }

    // MARK: - CatalogueRepository

    public func replaceCatalogue(
        playlistId: UUID,
        categories: [IPTVDomain.Category],
        channels: [Channel],
        movies: [Movie],
        series: [Series]
    ) async throws {
        try modelContext.delete(model: CategoryEntity.self, where: #Predicate { $0.playlistId == playlistId })
        try modelContext.delete(model: ChannelEntity.self, where: #Predicate { $0.playlistId == playlistId })
        try modelContext.delete(model: MovieEntity.self, where: #Predicate { $0.playlistId == playlistId })
        try modelContext.delete(model: SeriesEntity.self, where: #Predicate { $0.playlistId == playlistId })

        for category in categories {
            modelContext.insert(
                CategoryEntity(
                    id: category.id,
                    playlistId: category.playlistId,
                    typeRaw: category.type.rawValue,
                    name: category.name,
                    sortOrder: category.sortOrder
                )
            )
        }

        for channel in channels {
            modelContext.insert(
                ChannelEntity(
                    id: channel.id,
                    playlistId: channel.playlistId,
                    providerId: channel.providerId,
                    name: channel.name,
                    streamURLString: channel.streamURL.absoluteString,
                    logoURLString: channel.logoURL?.absoluteString,
                    categoryId: channel.categoryId,
                    categoryName: channel.categoryName,
                    tvgId: channel.tvgId,
                    number: channel.number
                )
            )
        }

        for movie in movies {
            modelContext.insert(
                MovieEntity(
                    id: movie.id,
                    playlistId: movie.playlistId,
                    providerId: movie.providerId,
                    name: movie.name,
                    streamURLString: movie.streamURL.absoluteString,
                    posterURLString: movie.posterURL?.absoluteString,
                    categoryId: movie.categoryId,
                    categoryName: movie.categoryName,
                    plot: movie.plot,
                    year: movie.year,
                    genre: movie.genre,
                    durationSeconds: movie.durationSeconds
                )
            )
        }

        for item in series {
            modelContext.insert(
                SeriesEntity(
                    id: item.id,
                    playlistId: item.playlistId,
                    providerId: item.providerId,
                    name: item.name,
                    posterURLString: item.posterURL?.absoluteString,
                    categoryId: item.categoryId,
                    categoryName: item.categoryName,
                    plot: item.plot,
                    year: item.year,
                    genre: item.genre
                )
            )
        }

        try modelContext.save()
    }

    public func fetchCategories(playlistId: UUID, type: ContentType) async throws -> [IPTVDomain.Category] {
        let typeRaw = type.rawValue
        let descriptor = FetchDescriptor<CategoryEntity>(
            predicate: #Predicate { $0.playlistId == playlistId && $0.typeRaw == typeRaw },
            sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.name)]
        )
        return try modelContext.fetch(descriptor).map { $0.toDomain() }
    }

    public func fetchChannels(playlistId: UUID, categoryId: String?, query: String?) async throws -> [Channel] {
        let descriptor = FetchDescriptor<ChannelEntity>(
            predicate: #Predicate { $0.playlistId == playlistId },
            sortBy: [SortDescriptor(\.number), SortDescriptor(\.name)]
        )
        let trimmedQuery = query?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return try modelContext.fetch(descriptor)
            .compactMap { $0.toDomain() }
            .filter { channel in
                let matchesCat = categoryId == nil || channel.categoryId == categoryId
                let matchesQuery = trimmedQuery.isEmpty || channel.name.localizedCaseInsensitiveContains(trimmedQuery)
                return matchesCat && matchesQuery
            }
    }

    public func fetchMovies(playlistId: UUID, categoryId: String?, query: String?) async throws -> [Movie] {
        let descriptor = FetchDescriptor<MovieEntity>(
            predicate: #Predicate { $0.playlistId == playlistId },
            sortBy: [SortDescriptor(\.name)]
        )
        let trimmedQuery = query?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return try modelContext.fetch(descriptor)
            .compactMap { $0.toDomain() }
            .filter { movie in
                let matchesCat = categoryId == nil || movie.categoryId == categoryId
                let matchesQuery = trimmedQuery.isEmpty || movie.name.localizedCaseInsensitiveContains(trimmedQuery)
                return matchesCat && matchesQuery
            }
    }

    public func fetchSeries(playlistId: UUID, categoryId: String?, query: String?) async throws -> [Series] {
        let descriptor = FetchDescriptor<SeriesEntity>(
            predicate: #Predicate { $0.playlistId == playlistId },
            sortBy: [SortDescriptor(\.name)]
        )
        let trimmedQuery = query?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return try modelContext.fetch(descriptor)
            .map { $0.toDomain() }
            .filter { item in
                let matchesCat = categoryId == nil || item.categoryId == categoryId
                let matchesQuery = trimmedQuery.isEmpty || item.name.localizedCaseInsensitiveContains(trimmedQuery)
                return matchesCat && matchesQuery
            }
    }

    public func replaceEpisodes(seriesId: String, episodes: [Episode]) async throws {
        try modelContext.delete(model: EpisodeEntity.self, where: #Predicate { $0.seriesId == seriesId })
        for episode in episodes {
            modelContext.insert(
                EpisodeEntity(
                    id: episode.id,
                    seriesId: episode.seriesId,
                    seasonNumber: episode.seasonNumber,
                    episodeNumber: episode.episodeNumber,
                    title: episode.title,
                    streamURLString: episode.streamURL.absoluteString,
                    durationSeconds: episode.durationSeconds
                )
            )
        }
        try modelContext.save()
    }

    public func fetchEpisodes(seriesId: String) async throws -> [Episode] {
        let descriptor = FetchDescriptor<EpisodeEntity>(
            predicate: #Predicate { $0.seriesId == seriesId },
            sortBy: [SortDescriptor(\.seasonNumber), SortDescriptor(\.episodeNumber)]
        )
        return try modelContext.fetch(descriptor).compactMap { $0.toDomain() }
    }

    // MARK: - UserActivityRepository

    public func toggleFavorite(playlistId: UUID, contentType: ContentType, contentId: String) async throws -> Bool {
        let compositeId = "\(playlistId.uuidString)::\(contentType.rawValue)::\(contentId)"
        let descriptor = FetchDescriptor<FavoriteEntity>(predicate: #Predicate { $0.id == compositeId })
        if let existing = try modelContext.fetch(descriptor).first {
            modelContext.delete(existing)
            try modelContext.save()
            return false
        } else {
            modelContext.insert(
                FavoriteEntity(
                    id: compositeId,
                    playlistId: playlistId,
                    contentTypeRaw: contentType.rawValue,
                    contentId: contentId,
                    createdAt: Date()
                )
            )
            try modelContext.save()
            return true
        }
    }

    public func fetchFavorites(playlistId: UUID) async throws -> [Favorite] {
        let descriptor = FetchDescriptor<FavoriteEntity>(
            predicate: #Predicate { $0.playlistId == playlistId },
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        return try modelContext.fetch(descriptor).map { $0.toDomain() }
    }

    public func saveWatchProgress(_ progress: WatchProgress) async throws {
        let targetId = progress.contentId
        let descriptor = FetchDescriptor<WatchProgressEntity>(predicate: #Predicate { $0.contentId == targetId })
        if let existing = try modelContext.fetch(descriptor).first {
            existing.contentTypeRaw = progress.contentType.rawValue
            existing.positionSeconds = progress.positionSeconds
            existing.durationSeconds = progress.durationSeconds
            existing.updatedAt = progress.updatedAt
        } else {
            modelContext.insert(
                WatchProgressEntity(
                    contentId: progress.contentId,
                    contentTypeRaw: progress.contentType.rawValue,
                    positionSeconds: progress.positionSeconds,
                    durationSeconds: progress.durationSeconds,
                    updatedAt: progress.updatedAt
                )
            )
        }
        try modelContext.save()
    }

    public func fetchWatchProgress(contentId: String) async throws -> WatchProgress? {
        let descriptor = FetchDescriptor<WatchProgressEntity>(predicate: #Predicate { $0.contentId == contentId })
        return try modelContext.fetch(descriptor).first?.toDomain()
    }

    public func fetchAllWatchProgress() async throws -> [WatchProgress] {
        let descriptor = FetchDescriptor<WatchProgressEntity>(sortBy: [SortDescriptor(\.updatedAt, order: .reverse)])
        return try modelContext.fetch(descriptor).map { $0.toDomain() }
    }

    public func recordHistory(_ entry: PlaybackHistoryEntry) async throws {
        modelContext.insert(
            PlaybackHistoryEntity(
                id: entry.id,
                playlistId: entry.playlistId,
                contentTypeRaw: entry.contentType.rawValue,
                contentId: entry.contentId,
                title: entry.title,
                playedAt: entry.playedAt
            )
        )
        try modelContext.save()
    }

    public func fetchHistory(limit: Int) async throws -> [PlaybackHistoryEntry] {
        var descriptor = FetchDescriptor<PlaybackHistoryEntity>(sortBy: [SortDescriptor(\.playedAt, order: .reverse)])
        descriptor.fetchLimit = max(1, limit)
        return try modelContext.fetch(descriptor).map { $0.toDomain() }
    }

    public func clearHistory() async throws {
        try modelContext.delete(model: PlaybackHistoryEntity.self)
        try modelContext.save()
    }

    // MARK: - EPGRepository

    public func replaceEPG(playlistId: UUID, channels: [EPGChannel], programs: [EPGProgram]) async throws {
        try modelContext.delete(model: EPGChannelEntity.self, where: #Predicate { $0.playlistId == playlistId })
        try modelContext.delete(model: EPGProgramEntity.self, where: #Predicate { $0.playlistId == playlistId })

        for ch in channels {
            modelContext.insert(
                EPGChannelEntity(
                    id: ch.id,
                    playlistId: ch.playlistId,
                    displayName: ch.displayName,
                    iconURLString: ch.iconURL?.absoluteString
                )
            )
        }
        for prog in programs {
            modelContext.insert(
                EPGProgramEntity(
                    id: prog.id,
                    playlistId: prog.playlistId,
                    channelId: prog.channelId,
                    startUTC: prog.startUTC,
                    endUTC: prog.endUTC,
                    title: prog.title,
                    programDescription: prog.description
                )
            )
        }
        try modelContext.save()
    }

    public func fetchCurrentAndNextPrograms(
        playlistId: UUID,
        channelId: String,
        at date: Date
    ) async throws -> (current: EPGProgram?, next: EPGProgram?) {
        let descriptor = FetchDescriptor<EPGProgramEntity>(
            predicate: #Predicate {
                $0.playlistId == playlistId && $0.channelId == channelId && $0.endUTC > date
            },
            sortBy: [SortDescriptor(\.startUTC)]
        )
        let upcoming = try modelContext.fetch(descriptor).map { $0.toDomain() }
        let current = upcoming.first { $0.startUTC <= date && $0.endUTC > date }
        let next = upcoming.first { $0.startUTC > date }
        return (current, next)
    }

    // MARK: - DownloadRepository

    public func fetchDownloads() async throws -> [DownloadItem] {
        let descriptor = FetchDescriptor<DownloadItemEntity>(sortBy: [SortDescriptor(\.title)])
        return try modelContext.fetch(descriptor).compactMap { $0.toDomain() }
    }

    public func upsertDownload(_ item: DownloadItem) async throws {
        let targetId = item.id
        let descriptor = FetchDescriptor<DownloadItemEntity>(predicate: #Predicate { $0.id == targetId })
        if let existing = try modelContext.fetch(descriptor).first {
            existing.localFilePath = item.localFilePath
            existing.bytesDownloaded = item.bytesDownloaded
            existing.totalBytes = item.totalBytes
            existing.statusRaw = item.status.rawValue
            existing.retryCount = item.retryCount
            existing.errorMessage = item.errorMessage
        } else {
            modelContext.insert(
                DownloadItemEntity(
                    id: item.id,
                    playlistId: item.playlistId,
                    contentId: item.contentId,
                    title: item.title,
                    sourceURLString: item.sourceURL.absoluteString,
                    localFilePath: item.localFilePath,
                    bytesDownloaded: item.bytesDownloaded,
                    totalBytes: item.totalBytes,
                    statusRaw: item.status.rawValue,
                    retryCount: item.retryCount,
                    errorMessage: item.errorMessage
                )
            )
        }
        try modelContext.save()
    }

    public func deleteDownload(id: UUID) async throws {
        try modelContext.delete(model: DownloadItemEntity.self, where: #Predicate { $0.id == id })
        try modelContext.save()
    }
}
