import Foundation
import SwiftData
import IPTVDomain

public enum SimpleIPTVSchemaV1: VersionedSchema {
    public static var versionIdentifier = Schema.Version(1, 0, 0)

    public static var models: [any PersistentModel.Type] {
        [
            PlaylistEntity.self,
            CategoryEntity.self,
            ChannelEntity.self,
            MovieEntity.self,
            SeriesEntity.self,
            EpisodeEntity.self,
            EPGChannelEntity.self,
            EPGProgramEntity.self,
            FavoriteEntity.self,
            WatchProgressEntity.self,
            PlaybackHistoryEntity.self,
            DownloadItemEntity.self
        ]
    }
}

public enum SimpleIPTVMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] {
        [SimpleIPTVSchemaV1.self]
    }

    public static var stages: [MigrationStage] {
        []
    }
}

@Model
public final class PlaylistEntity {
    @Attribute(.unique) public var id: UUID
    public var displayName: String
    public var sourceTypeRaw: String
    /// Opaque Keychain key reference only. Never store raw passwords or tokenized URLs here.
    public var credentialRefKey: String
    public var epgURLString: String?
    public var allowVodDownloads: Bool
    public var statusRaw: String
    public var lastRefreshAt: Date?
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID,
        displayName: String,
        sourceTypeRaw: String,
        credentialRefKey: String,
        epgURLString: String? = nil,
        allowVodDownloads: Bool = false,
        statusRaw: String,
        lastRefreshAt: Date? = nil,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.id = id
        self.displayName = displayName
        self.sourceTypeRaw = sourceTypeRaw
        self.credentialRefKey = credentialRefKey
        self.epgURLString = epgURLString
        self.allowVodDownloads = allowVodDownloads
        self.statusRaw = statusRaw
        self.lastRefreshAt = lastRefreshAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public func toDomain() -> Playlist {
        Playlist(
            id: id,
            displayName: displayName,
            sourceType: PlaylistSourceType(rawValue: sourceTypeRaw) ?? .m3uURL,
            credentialRef: PlaylistCredentialReference(key: credentialRefKey),
            epgURL: epgURLString.flatMap(URL.init(string:)),
            allowVodDownloads: allowVodDownloads,
            status: PlaylistStatus(rawValue: statusRaw) ?? .needsAttention,
            lastRefreshAt: lastRefreshAt,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }
}

@Model
public final class CategoryEntity {
    @Attribute(.unique) public var id: String
    public var playlistId: UUID
    public var typeRaw: String
    public var name: String
    public var sortOrder: Int

    public init(id: String, playlistId: UUID, typeRaw: String, name: String, sortOrder: Int) {
        self.id = id
        self.playlistId = playlistId
        self.typeRaw = typeRaw
        self.name = name
        self.sortOrder = sortOrder
    }

    public func toDomain() -> IPTVDomain.Category {
        IPTVDomain.Category(
            id: id,
            playlistId: playlistId,
            type: ContentType(rawValue: typeRaw) ?? .live,
            name: name,
            sortOrder: sortOrder
        )
    }
}

@Model
public final class ChannelEntity {
    @Attribute(.unique) public var id: String
    public var playlistId: UUID
    public var providerId: String
    public var name: String
    public var streamURLString: String
    public var logoURLString: String?
    public var categoryId: String
    public var categoryName: String
    public var tvgId: String?
    public var number: Int?

    public init(
        id: String,
        playlistId: UUID,
        providerId: String,
        name: String,
        streamURLString: String,
        logoURLString: String? = nil,
        categoryId: String,
        categoryName: String,
        tvgId: String? = nil,
        number: Int? = nil
    ) {
        self.id = id
        self.playlistId = playlistId
        self.providerId = providerId
        self.name = name
        self.streamURLString = streamURLString
        self.logoURLString = logoURLString
        self.categoryId = categoryId
        self.categoryName = categoryName
        self.tvgId = tvgId
        self.number = number
    }

    public func toDomain() -> Channel? {
        guard let url = URL(string: streamURLString) else { return nil }
        return Channel(
            id: id,
            playlistId: playlistId,
            providerId: providerId,
            name: name,
            streamURL: url,
            logoURL: logoURLString.flatMap(URL.init(string:)),
            categoryId: categoryId,
            categoryName: categoryName,
            tvgId: tvgId,
            number: number
        )
    }
}

@Model
public final class MovieEntity {
    @Attribute(.unique) public var id: String
    public var playlistId: UUID
    public var providerId: String
    public var name: String
    public var streamURLString: String
    public var posterURLString: String?
    public var categoryId: String
    public var categoryName: String
    public var plot: String?
    public var year: String?
    public var genre: String?
    public var durationSeconds: Int?

    public init(
        id: String,
        playlistId: UUID,
        providerId: String,
        name: String,
        streamURLString: String,
        posterURLString: String? = nil,
        categoryId: String,
        categoryName: String,
        plot: String? = nil,
        year: String? = nil,
        genre: String? = nil,
        durationSeconds: Int? = nil
    ) {
        self.id = id
        self.playlistId = playlistId
        self.providerId = providerId
        self.name = name
        self.streamURLString = streamURLString
        self.posterURLString = posterURLString
        self.categoryId = categoryId
        self.categoryName = categoryName
        self.plot = plot
        self.year = year
        self.genre = genre
        self.durationSeconds = durationSeconds
    }

    public func toDomain() -> Movie? {
        guard let url = URL(string: streamURLString) else { return nil }
        return Movie(
            id: id,
            playlistId: playlistId,
            providerId: providerId,
            name: name,
            streamURL: url,
            posterURL: posterURLString.flatMap(URL.init(string:)),
            categoryId: categoryId,
            categoryName: categoryName,
            plot: plot,
            year: year,
            genre: genre,
            durationSeconds: durationSeconds
        )
    }
}

@Model
public final class SeriesEntity {
    @Attribute(.unique) public var id: String
    public var playlistId: UUID
    public var providerId: String
    public var name: String
    public var posterURLString: String?
    public var categoryId: String
    public var categoryName: String
    public var plot: String?
    public var year: String?
    public var genre: String?

    public init(
        id: String,
        playlistId: UUID,
        providerId: String,
        name: String,
        posterURLString: String? = nil,
        categoryId: String,
        categoryName: String,
        plot: String? = nil,
        year: String? = nil,
        genre: String? = nil
    ) {
        self.id = id
        self.playlistId = playlistId
        self.providerId = providerId
        self.name = name
        self.posterURLString = posterURLString
        self.categoryId = categoryId
        self.categoryName = categoryName
        self.plot = plot
        self.year = year
        self.genre = genre
    }

    public func toDomain() -> Series {
        Series(
            id: id,
            playlistId: playlistId,
            providerId: providerId,
            name: name,
            posterURL: posterURLString.flatMap(URL.init(string:)),
            categoryId: categoryId,
            categoryName: categoryName,
            plot: plot,
            year: year,
            genre: genre
        )
    }
}

@Model
public final class EpisodeEntity {
    @Attribute(.unique) public var id: String
    public var seriesId: String
    public var seasonNumber: Int
    public var episodeNumber: Int
    public var title: String
    public var streamURLString: String
    public var durationSeconds: Int?

    public init(
        id: String,
        seriesId: String,
        seasonNumber: Int,
        episodeNumber: Int,
        title: String,
        streamURLString: String,
        durationSeconds: Int? = nil
    ) {
        self.id = id
        self.seriesId = seriesId
        self.seasonNumber = seasonNumber
        self.episodeNumber = episodeNumber
        self.title = title
        self.streamURLString = streamURLString
        self.durationSeconds = durationSeconds
    }

    public func toDomain() -> Episode? {
        guard let url = URL(string: streamURLString) else { return nil }
        return Episode(
            id: id,
            seriesId: seriesId,
            seasonNumber: seasonNumber,
            episodeNumber: episodeNumber,
            title: title,
            streamURL: url,
            durationSeconds: durationSeconds
        )
    }
}

@Model
public final class EPGChannelEntity {
    @Attribute(.unique) public var id: String
    public var playlistId: UUID
    public var displayName: String
    public var iconURLString: String?

    public init(id: String, playlistId: UUID, displayName: String, iconURLString: String? = nil) {
        self.id = id
        self.playlistId = playlistId
        self.displayName = displayName
        self.iconURLString = iconURLString
    }
}

@Model
public final class EPGProgramEntity {
    @Attribute(.unique) public var id: String
    public var playlistId: UUID
    public var channelId: String
    public var startUTC: Date
    public var endUTC: Date
    public var title: String
    public var programDescription: String?

    public init(
        id: String,
        playlistId: UUID,
        channelId: String,
        startUTC: Date,
        endUTC: Date,
        title: String,
        programDescription: String? = nil
    ) {
        self.id = id
        self.playlistId = playlistId
        self.channelId = channelId
        self.startUTC = startUTC
        self.endUTC = endUTC
        self.title = title
        self.programDescription = programDescription
    }

    public func toDomain() -> EPGProgram {
        EPGProgram(
            id: id,
            playlistId: playlistId,
            channelId: channelId,
            startUTC: startUTC,
            endUTC: endUTC,
            title: title,
            description: programDescription
        )
    }
}

@Model
public final class FavoriteEntity {
    @Attribute(.unique) public var id: String
    public var playlistId: UUID
    public var contentTypeRaw: String
    public var contentId: String
    public var createdAt: Date

    public init(id: String, playlistId: UUID, contentTypeRaw: String, contentId: String, createdAt: Date) {
        self.id = id
        self.playlistId = playlistId
        self.contentTypeRaw = contentTypeRaw
        self.contentId = contentId
        self.createdAt = createdAt
    }

    public func toDomain() -> Favorite {
        Favorite(
            id: id,
            playlistId: playlistId,
            contentType: ContentType(rawValue: contentTypeRaw) ?? .live,
            contentId: contentId,
            createdAt: createdAt
        )
    }
}

@Model
public final class WatchProgressEntity {
    @Attribute(.unique) public var contentId: String
    public var contentTypeRaw: String
    public var positionSeconds: Double
    public var durationSeconds: Double
    public var updatedAt: Date

    public init(
        contentId: String,
        contentTypeRaw: String,
        positionSeconds: Double,
        durationSeconds: Double,
        updatedAt: Date
    ) {
        self.contentId = contentId
        self.contentTypeRaw = contentTypeRaw
        self.positionSeconds = positionSeconds
        self.durationSeconds = durationSeconds
        self.updatedAt = updatedAt
    }

    public func toDomain() -> WatchProgress {
        WatchProgress(
            contentId: contentId,
            contentType: ContentType(rawValue: contentTypeRaw) ?? .movie,
            positionSeconds: positionSeconds,
            durationSeconds: durationSeconds,
            updatedAt: updatedAt
        )
    }
}

@Model
public final class PlaybackHistoryEntity {
    @Attribute(.unique) public var id: UUID
    public var playlistId: UUID
    public var contentTypeRaw: String
    public var contentId: String
    public var title: String
    public var playedAt: Date

    public init(
        id: UUID,
        playlistId: UUID,
        contentTypeRaw: String,
        contentId: String,
        title: String,
        playedAt: Date
    ) {
        self.id = id
        self.playlistId = playlistId
        self.contentTypeRaw = contentTypeRaw
        self.contentId = contentId
        self.title = title
        self.playedAt = playedAt
    }

    public func toDomain() -> PlaybackHistoryEntry {
        PlaybackHistoryEntry(
            id: id,
            playlistId: playlistId,
            contentType: ContentType(rawValue: contentTypeRaw) ?? .live,
            contentId: contentId,
            title: title,
            playedAt: playedAt
        )
    }
}

@Model
public final class DownloadItemEntity {
    @Attribute(.unique) public var id: UUID
    public var playlistId: UUID
    public var contentId: String
    public var title: String
    public var sourceURLString: String
    public var localFilePath: String?
    public var bytesDownloaded: Int64
    public var totalBytes: Int64?
    public var statusRaw: String
    public var retryCount: Int
    public var errorMessage: String?

    public init(
        id: UUID,
        playlistId: UUID,
        contentId: String,
        title: String,
        sourceURLString: String,
        localFilePath: String? = nil,
        bytesDownloaded: Int64 = 0,
        totalBytes: Int64? = nil,
        statusRaw: String,
        retryCount: Int = 0,
        errorMessage: String? = nil
    ) {
        self.id = id
        self.playlistId = playlistId
        self.contentId = contentId
        self.title = title
        self.sourceURLString = sourceURLString
        self.localFilePath = localFilePath
        self.bytesDownloaded = bytesDownloaded
        self.totalBytes = totalBytes
        self.statusRaw = statusRaw
        self.retryCount = retryCount
        self.errorMessage = errorMessage
    }

    public func toDomain() -> DownloadItem? {
        guard let url = URL(string: sourceURLString) else { return nil }
        return DownloadItem(
            id: id,
            playlistId: playlistId,
            contentId: contentId,
            title: title,
            sourceURL: url,
            localFilePath: localFilePath,
            bytesDownloaded: bytesDownloaded,
            totalBytes: totalBytes,
            status: DownloadStatus(rawValue: statusRaw) ?? .queued,
            retryCount: retryCount,
            errorMessage: errorMessage
        )
    }
}
