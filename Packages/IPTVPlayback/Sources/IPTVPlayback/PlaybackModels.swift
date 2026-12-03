import Foundation
import IPTVCore
import IPTVDomain

public enum PlaybackState: Equatable, Sendable {
    case idle
    case loading
    case playing
    case paused
    case stalled
    case ended
    case failed(AppError)
}

public struct MediaTrackOption: Identifiable, Hashable, Sendable {
    public let id: String
    public let displayName: String
    public let languageCode: String?
    public let isSelected: Bool

    public init(id: String, displayName: String, languageCode: String?, isSelected: Bool) {
        self.id = id
        self.displayName = displayName
        self.languageCode = languageCode
        self.isSelected = isSelected
    }
}

public struct PlaybackRequest: Equatable, Sendable {
    public let playlistId: UUID
    public let contentId: String
    public let contentType: ContentType
    public let title: String
    public let subtitle: String?
    public let streamURL: URL
    public let resumePositionSeconds: TimeInterval?

    public init(
        playlistId: UUID,
        contentId: String,
        contentType: ContentType,
        title: String,
        subtitle: String? = nil,
        streamURL: URL,
        resumePositionSeconds: TimeInterval? = nil
    ) {
        self.playlistId = playlistId
        self.contentId = contentId
        self.contentType = contentType
        self.title = title
        self.subtitle = subtitle
        self.streamURL = streamURL
        self.resumePositionSeconds = resumePositionSeconds
    }
}
