import XCTest
@testable import IPTVPlayback

final class HybridPlaybackEngineTests: XCTestCase {
    func testShouldPreferVLC_ForNonNativeContainersAndSchemes() {
        XCTAssertTrue(HybridPlaybackEngine.shouldPreferVLC(for: URL(string: "http://example.com/live/u/p/123.ts")!))
        XCTAssertTrue(HybridPlaybackEngine.shouldPreferVLC(for: URL(string: "http://example.com/movie/u/p/123.mkv")!))
        XCTAssertTrue(HybridPlaybackEngine.shouldPreferVLC(for: URL(string: "http://example.com/movie/u/p/123.avi")!))
        XCTAssertTrue(HybridPlaybackEngine.shouldPreferVLC(for: URL(string: "rtsp://example.com/stream")!))
        XCTAssertTrue(HybridPlaybackEngine.shouldPreferVLC(for: URL(string: "rtmp://example.com/live/stream")!))

        XCTAssertFalse(HybridPlaybackEngine.shouldPreferVLC(for: URL(string: "http://example.com/live/u/p/123.m3u8")!))
        XCTAssertFalse(HybridPlaybackEngine.shouldPreferVLC(for: URL(string: "https://example.com/movie/u/p/123.mp4")!))
    }

    func testXtreamTSFallbackURL_ConvertsLiveM3U8ToTS() {
        let m3u8 = URL(string: "http://example.com:8080/live/user/pass/42.m3u8")!
        let ts = HybridPlaybackEngine.xtreamTSFallbackURL(from: m3u8)
        XCTAssertEqual(ts?.absoluteString, "http://example.com:8080/live/user/pass/42.ts")

        let vod = URL(string: "http://example.com:8080/movie/user/pass/42.mp4")!
        XCTAssertNil(HybridPlaybackEngine.xtreamTSFallbackURL(from: vod))
    }
}
