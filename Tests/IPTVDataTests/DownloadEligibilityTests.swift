import XCTest
import IPTVDomain
@testable import IPTVData

final class DownloadEligibilityTests: XCTestCase {
    private let policy = DownloadEligibilityPolicy()

    private func makePlaylist(allowVodDownloads: Bool) -> Playlist {
        Playlist(
            displayName: "VOD Playlist",
            sourceType: .xtream,
            credentialRef: PlaylistCredentialReference(key: "cred-1"),
            allowVodDownloads: allowVodDownloads
        )
    }

    func testEvaluate_BlocksLiveTVEvenWhenAuthorized() {
        let decision = policy.evaluate(
            playlist: makePlaylist(allowVodDownloads: true),
            contentType: .live,
            sourceURL: URL(string: "https://example.com/live.m3u8")!,
            isOnWiFi: true,
            wifiOnlyPreference: true,
            availableDiskBytes: 2_000_000_000
        )
        guard case .denied = decision else {
            return XCTFail("Live TV should never be eligible for download")
        }
    }

    func testEvaluate_BlocksUnauthorizedPlaylist() {
        let decision = policy.evaluate(
            playlist: makePlaylist(allowVodDownloads: false),
            contentType: .movie,
            sourceURL: URL(string: "https://example.com/movie.mp4")!,
            isOnWiFi: true,
            wifiOnlyPreference: true,
            availableDiskBytes: 2_000_000_000
        )
        guard case .denied = decision else {
            return XCTFail("Unauthorized playlist should be denied")
        }
    }

    func testEvaluate_BlocksCellularWhenWiFiOnlyEnabled() {
        let decision = policy.evaluate(
            playlist: makePlaylist(allowVodDownloads: true),
            contentType: .movie,
            sourceURL: URL(string: "https://example.com/movie.mp4")!,
            isOnWiFi: false,
            wifiOnlyPreference: true,
            availableDiskBytes: 2_000_000_000
        )
        guard case .denied = decision else {
            return XCTFail("Cellular download should be denied when Wi-Fi only is enabled")
        }
    }

    func testEvaluate_AllowsAuthorizedMovieWithSufficientSpace() {
        let decision = policy.evaluate(
            playlist: makePlaylist(allowVodDownloads: true),
            contentType: .movie,
            sourceURL: URL(string: "https://example.com/movie.mp4")!,
            isOnWiFi: true,
            wifiOnlyPreference: true,
            availableDiskBytes: 2_000_000_000
        )
        XCTAssertEqual(decision, .allowed)
    }
}
