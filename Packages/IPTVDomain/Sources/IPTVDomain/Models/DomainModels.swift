import Foundation

/// Supported playlist source types. Strictly limited to M3U/M3U8 and Xtream Codes API.
public enum PlaylistSourceType: String, Codable, Sendable, CaseIterable {
    case m3uURL
    case m3uLocal
    case xtream
}

public enum PlaylistStatus: String, Codable, Sendable {
    case connected
    case refreshing
    case needsAttention
    case unavailable
}

public enum ContentType: String, Codable, Sendable {
    case live
    case movie
    case series
}

/// Opaque reference to a credential stored in iOS Keychain. Never holds raw secrets.
public struct PlaylistCredentialReference: Hashable, Codable, Sendable {
    public let key: String

    public init(key: String) {
        self.key = key
    }
}

public struct Playlist: Identifiable, Hashable, Sendable {
    public let id: UUID
    public var displayName: String
    public let sourceType: PlaylistSourceType
    public let credentialRef: PlaylistCredentialReference
    public var epgURL: URL?
    public var allowVodDownloads: Bool
    public var status: PlaylistStatus
    public var lastRefreshAt: Date?
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        displayName: String,
        sourceType: PlaylistSourceType,
        credentialRef: PlaylistCredentialReference,
        epgURL: URL? = nil,
        allowVodDownloads: Bool = false,
        status: PlaylistStatus = .connected,
        lastRefreshAt: Date? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.displayName = displayName
        self.sourceType = sourceType
        self.credentialRef = credentialRef
        self.epgURL = epgURL
        self.allowVodDownloads = allowVodDownloads
        self.status = status
        self.lastRefreshAt = lastRefreshAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct Category: Identifiable, Hashable, Sendable {
    public let id: String
    public let playlistId: UUID
    public let type: ContentType
    public let name: String
    public let sortOrder: Int

    public init(id: String, playlistId: UUID, type: ContentType, name: String, sortOrder: Int = 0) {
        self.id = id
        self.playlistId = playlistId
        self.type = type
        self.name = name
        self.sortOrder = sortOrder
    }
}

public struct Channel: Identifiable, Hashable, Sendable {
    public let id: String
    public let playlistId: UUID
    public let providerId: String
    public let name: String
    public let streamURL: URL
    public let logoURL: URL?
    public let categoryId: String
    public let categoryName: String
    public let tvgId: String?
    public let number: Int?

    public init(
        id: String,
        playlistId: UUID,
        providerId: String,
        name: String,
        streamURL: URL,
        logoURL: URL? = nil,
        categoryId: String,
        categoryName: String,
        tvgId: String? = nil,
        number: Int? = nil
    ) {
        self.id = id
        self.playlistId = playlistId
        self.providerId = providerId
        self.name = name
        self.streamURL = streamURL
        self.logoURL = logoURL
        self.categoryId = categoryId
        self.categoryName = categoryName
        self.tvgId = tvgId
        self.number = number
    }
}

public struct Movie: Identifiable, Hashable, Sendable {
    public let id: String
    public let playlistId: UUID
    public let providerId: String
    public let name: String
    public let streamURL: URL
    public let posterURL: URL?
    public let categoryId: String
    public let categoryName: String
    public let plot: String?
    public let year: String?
    public let genre: String?
    public let durationSeconds: Int?

    public init(
        id: String,
        playlistId: UUID,
        providerId: String,
        name: String,
        streamURL: URL,
        posterURL: URL? = nil,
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
        self.streamURL = streamURL
        self.posterURL = posterURL
        self.categoryId = categoryId
        self.categoryName = categoryName
        self.plot = plot
        self.year = year
        self.genre = genre
        self.durationSeconds = durationSeconds
    }
}

public struct Series: Identifiable, Hashable, Sendable {
    public let id: String
    public let playlistId: UUID
    public let providerId: String
    public let name: String
    public let posterURL: URL?
    public let categoryId: String
    public let categoryName: String
    public let plot: String?
    public let year: String?
    public let genre: String?

    public init(
        id: String,
        playlistId: UUID,
        providerId: String,
        name: String,
        posterURL: URL? = nil,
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
        self.posterURL = posterURL
        self.categoryId = categoryId
        self.categoryName = categoryName
        self.plot = plot
        self.year = year
        self.genre = genre
    }
}

public struct Episode: Identifiable, Hashable, Sendable {
    public let id: String
    public let seriesId: String
    public let seasonNumber: Int
    public let episodeNumber: Int
    public let title: String
    public let streamURL: URL
    public let durationSeconds: Int?

    public init(
        id: String,
        seriesId: String,
        seasonNumber: Int,
        episodeNumber: Int,
        title: String,
        streamURL: URL,
        durationSeconds: Int? = nil
    ) {
        self.id = id
        self.seriesId = seriesId
        self.seasonNumber = seasonNumber
        self.episodeNumber = episodeNumber
        self.title = title
        self.streamURL = streamURL
        self.durationSeconds = durationSeconds
    }
}

public struct WatchProgress: Hashable, Sendable {
    public let contentId: String
    public let contentType: ContentType
    public let positionSeconds: TimeInterval
    public let durationSeconds: TimeInterval
    public let updatedAt: Date

    public init(
        contentId: String,
        contentType: ContentType,
        positionSeconds: TimeInterval,
        durationSeconds: TimeInterval,
        updatedAt: Date = Date()
    ) {
        self.contentId = contentId
        self.contentType = contentType
        self.positionSeconds = positionSeconds
        self.durationSeconds = durationSeconds
        self.updatedAt = updatedAt
    }

    public var progressFraction: Double {
        guard durationSeconds > 0 else { return 0 }
        return min(max(positionSeconds / durationSeconds, 0), 1)
    }
}

public enum DownloadStatus: String, Codable, Sendable {
    case queued
    case downloading
    case paused
    case completed
    case failed
}

public struct DownloadItem: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let playlistId: UUID
    public let contentId: String
    public let title: String
    public let sourceURL: URL
    public var localFilePath: String?
    public var bytesDownloaded: Int64
    public var totalBytes: Int64?
    public var status: DownloadStatus
    public var retryCount: Int
    public var errorMessage: String?

    public init(
        id: UUID = UUID(),
        playlistId: UUID,
        contentId: String,
        title: String,
        sourceURL: URL,
        localFilePath: String? = nil,
        bytesDownloaded: Int64 = 0,
        totalBytes: Int64? = nil,
        status: DownloadStatus = .queued,
        retryCount: Int = 0,
        errorMessage: String? = nil
    ) {
        self.id = id
        self.playlistId = playlistId
        self.contentId = contentId
        self.title = title
        self.sourceURL = sourceURL
        self.localFilePath = localFilePath
        self.bytesDownloaded = bytesDownloaded
        self.totalBytes = totalBytes
        self.status = status
        self.retryCount = retryCount
        self.errorMessage = errorMessage
    }

    public var progressFraction: Double {
        guard let totalBytes, totalBytes > 0 else { return 0 }
        return min(max(Double(bytesDownloaded) / Double(totalBytes), 0), 1)
    }
}

public struct EPGChannel: Identifiable, Hashable, Sendable {
    public let id: String
    public let playlistId: UUID
    public let displayName: String
    public let iconURL: URL?

    public init(id: String, playlistId: UUID, displayName: String, iconURL: URL? = nil) {
        self.id = id
        self.playlistId = playlistId
        self.displayName = displayName
        self.iconURL = iconURL
    }
}

public struct EPGProgram: Identifiable, Hashable, Sendable {
    public let id: String
    public let playlistId: UUID
    public let channelId: String
    public let startUTC: Date
    public let endUTC: Date
    public let title: String
    public let description: String?

    public init(
        id: String,
        playlistId: UUID,
        channelId: String,
        startUTC: Date,
        endUTC: Date,
        title: String,
        description: String? = nil
    ) {
        self.id = id
        self.playlistId = playlistId
        self.channelId = channelId
        self.startUTC = startUTC
        self.endUTC = endUTC
        self.title = title
        self.description = description
    }
}

public struct Favorite: Identifiable, Hashable, Sendable {
    public let id: String
    public let playlistId: UUID
    public let contentType: ContentType
    public let contentId: String
    public let createdAt: Date

    public init(
        id: String,
        playlistId: UUID,
        contentType: ContentType,
        contentId: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.playlistId = playlistId
        self.contentType = contentType
        self.contentId = contentId
        self.createdAt = createdAt
    }
}

public struct PlaybackHistoryEntry: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let playlistId: UUID
    public let contentType: ContentType
    public let contentId: String
    public let title: String
    public let playedAt: Date

    public init(
        id: UUID = UUID(),
        playlistId: UUID,
        contentType: ContentType,
        contentId: String,
        title: String,
        playedAt: Date = Date()
    ) {
        self.id = id
        self.playlistId = playlistId
        self.contentType = contentType
        self.contentId = contentId
        self.title = title
        self.playedAt = playedAt
    }
}

/// Secret payload stored exclusively in Keychain (never in SwiftData or UserDefaults).
public enum PlaylistSecret: Codable, Equatable, Sendable {
    case m3uURL(url: URL)
    case m3uLocal(bookmarkOrFilename: String)
    case xtream(serverURL: URL, username: String, password: String)
}

