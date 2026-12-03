import AVFoundation
import XCTest
import IPTVCore
@testable import IPTVPlayback

final class PlaybackErrorClassifierTests: XCTestCase {
    func testClassify_UnsupportedMedia() {
        let err = NSError(domain: AVFoundationErrorDomain, code: AVError.fileFormatNotRecognized.rawValue)
        XCTAssertEqual(PlaybackErrorClassifier.classify(err), .unsupportedMedia)
    }

    func testClassify_NetworkTimeout() {
        let err = NSError(domain: NSURLErrorDomain, code: NSURLErrorTimedOut)
        XCTAssertEqual(PlaybackErrorClassifier.classify(err), .networkTimeout)
    }

    func testClassify_NetworkUnavailable() {
        let err = NSError(domain: NSURLErrorDomain, code: NSURLErrorNotConnectedToInternet)
        XCTAssertEqual(PlaybackErrorClassifier.classify(err), .networkUnavailable)
    }

    func testClassify_NilDefaultsToStreamUnavailable() {
        XCTAssertEqual(PlaybackErrorClassifier.classify(nil), .streamUnavailable)
    }
}
