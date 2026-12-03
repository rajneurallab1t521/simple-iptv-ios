import AVFoundation
import Foundation
import IPTVCore

/// Maps AVFoundation / URLError playback failures into typed AppError values.
public enum PlaybackErrorClassifier {
    public static func classify(_ error: Error?) -> AppError {
        guard let error else {
            return .streamUnavailable
        }
        let nsError = error as NSError

        if nsError.domain == AVFoundationErrorDomain {
            switch nsError.code {
            case AVError.fileFormatNotRecognized.rawValue,
                 AVError.decoderNotFound.rawValue,
                 AVError.decoderTemporarilyUnavailable.rawValue,
                 AVError.undecodableMediaData.rawValue,
                 AVError.contentIsNotAuthorized.rawValue,
                 AVError.applicationIsNotAuthorized.rawValue:
                return .unsupportedMedia
            case AVError.serverIncorrectlyConfigured.rawValue,
                 AVError.contentIsUnavailable.rawValue:
                return .streamUnavailable
            default:
                break
            }
        }

        if nsError.domain == NSURLErrorDomain {
            switch nsError.code {
            case NSURLErrorTimedOut:
                return .networkTimeout
            case NSURLErrorNotConnectedToInternet,
                 NSURLErrorNetworkConnectionLost,
                 NSURLErrorDataNotAllowed:
                return .networkUnavailable
            case NSURLErrorUserAuthenticationRequired:
                return .authenticationFailed
            case NSURLErrorCancelled:
                return .cancelled
            default:
                return .streamUnavailable
            }
        }

        if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? Error {
            return classify(underlying)
        }

        return .streamUnavailable
    }
}
