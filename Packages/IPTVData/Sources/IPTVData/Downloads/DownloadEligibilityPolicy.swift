import Foundation
import IPTVCore
import IPTVDomain

/// Enforces strict VOD-only offline download rules matching Simple IPTV policy.
public struct DownloadEligibilityPolicy: Sendable {
    public enum Decision: Equatable, Sendable {
        case allowed
        case denied(reason: String)
    }

    public init() {}

    public func evaluate(
        playlist: Playlist,
        contentType: ContentType,
        sourceURL: URL,
        isDRMProtected: Bool = false,
        isOnWiFi: Bool,
        wifiOnlyPreference: Bool,
        availableDiskBytes: Int64,
        minimumFreeBufferBytes: Int64 = 250 * 1024 * 1024 // 250 MB safety buffer
    ) -> Decision {
        if contentType == .live {
            return .denied(reason: "Live TV streams cannot be downloaded or recorded.")
        }
        guard playlist.allowVodDownloads else {
            return .denied(reason: "Offline VOD downloads are not authorized for this playlist.")
        }
        if isDRMProtected {
            return .denied(reason: "DRM-protected streams cannot be downloaded.")
        }
        guard case .success = URLValidator.validateNetworkURL(sourceURL.absoluteString) else {
            return .denied(reason: "Stream URL is not eligible for download.")
        }
        if wifiOnlyPreference && !isOnWiFi {
            return .denied(reason: "Wi-Fi only downloads is enabled in Settings.")
        }
        if availableDiskBytes < minimumFreeBufferBytes {
            return .denied(reason: "Insufficient device storage space available.")
        }
        return .allowed
    }
}
