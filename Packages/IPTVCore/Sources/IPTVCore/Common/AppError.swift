import Foundation

/// Typed application error taxonomy mapped to user-facing messages and recovery actions.
public enum AppError: Error, Equatable, Sendable {
    case invalidURL(String)
    case insecureHTTPRequiresConfirmation(URL)
    case playlistNotFound
    case unsupportedPlaylistStructure
    case emptyPlaylist
    case authenticationFailed
    case providerUnavailable(statusCode: Int?)
    case rateLimited
    case networkTimeout
    case networkUnavailable
    case streamUnavailable
    case unsupportedMedia
    case epgUnavailable
    case parsingLimitExceeded(String)
    case storageError(String)
    case cancelled
    case unknown(String)

    public enum RecoveryAction: String, Sendable {
        case retry
        case editCredentials
        case refreshPlaylist
        case chooseAnotherChannel
        case confirmInsecureHTTP
        case checkConnection
        case none
    }

    public var userTitle: String {
        switch self {
        case .invalidURL:
            return "Invalid URL"
        case .insecureHTTPRequiresConfirmation:
            return "Unencrypted Connection"
        case .playlistNotFound:
            return "Playlist Not Found"
        case .unsupportedPlaylistStructure:
            return "Unsupported Playlist"
        case .emptyPlaylist:
            return "Empty Playlist"
        case .authenticationFailed:
            return "Authentication Failed"
        case .providerUnavailable:
            return "Provider Unavailable"
        case .rateLimited:
            return "Too Many Requests"
        case .networkTimeout:
            return "Connection Timed Out"
        case .networkUnavailable:
            return "No Internet Connection"
        case .streamUnavailable:
            return "Stream Unavailable"
        case .unsupportedMedia:
            return "Unsupported Media Format"
        case .epgUnavailable:
            return "TV Guide Unavailable"
        case .parsingLimitExceeded:
            return "Playlist Too Large"
        case .storageError:
            return "Storage Error"
        case .cancelled:
            return "Cancelled"
        case .unknown:
            return "Something Went Wrong"
        }
    }

    public var userMessage: String {
        switch self {
        case .invalidURL(let reason):
            return "The URL is not valid: \(reason)"
        case .insecureHTTPRequiresConfirmation:
            return "This source uses unencrypted HTTP. Credentials and stream metadata may be visible on the network."
        case .playlistNotFound:
            return "The playlist could not be found at the provided location."
        case .unsupportedPlaylistStructure:
            return "The file or response does not match a supported M3U or Xtream format."
        case .emptyPlaylist:
            return "This playlist contains no playable channels, movies, or series."
        case .authenticationFailed:
            return "Your username, password, or playlist token was rejected by the provider."
        case .providerUnavailable(let code):
            if let code {
                return "The provider server returned an error (HTTP \(code))."
            }
            return "The provider server is currently unreachable."
        case .rateLimited:
            return "The provider is limiting requests right now. Please wait a moment and try again."
        case .networkTimeout:
            return "The server took too long to respond."
        case .networkUnavailable:
            return "Check your Wi-Fi or cellular connection and try again."
        case .streamUnavailable:
            return "This stream could not be loaded. It may be offline or temporarily unavailable."
        case .unsupportedMedia:
            return "This stream format or codec is not supported by the current playback engine."
        case .epgUnavailable:
            return "Program guide data could not be loaded for this source."
        case .parsingLimitExceeded(let detail):
            return "The playlist exceeded safe processing limits (\(detail))."
        case .storageError(let detail):
            return "Local storage operation failed: \(detail)"
        case .cancelled:
            return "The operation was cancelled."
        case .unknown(let detail):
            return detail.isEmpty ? "An unexpected error occurred." : detail
        }
    }

    public var suggestedAction: RecoveryAction {
        switch self {
        case .invalidURL, .authenticationFailed:
            return .editCredentials
        case .insecureHTTPRequiresConfirmation:
            return .confirmInsecureHTTP
        case .playlistNotFound, .emptyPlaylist, .unsupportedPlaylistStructure:
            return .refreshPlaylist
        case .streamUnavailable, .unsupportedMedia:
            return .chooseAnotherChannel
        case .networkUnavailable:
            return .checkConnection
        case .providerUnavailable, .rateLimited, .networkTimeout, .epgUnavailable, .unknown:
            return .retry
        case .parsingLimitExceeded, .storageError, .cancelled:
            return .none
        }
    }
}
