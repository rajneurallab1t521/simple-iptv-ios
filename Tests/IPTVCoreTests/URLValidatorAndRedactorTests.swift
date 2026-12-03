import XCTest
@testable import IPTVCore

final class URLValidatorAndRedactorTests: XCTestCase {
    func testValidateNetworkURL_AcceptsHTTPS() {
        let result = URLValidator.validateNetworkURL("https://example.com/playlist.m3u8")
        XCTAssertEqual(
            result,
            .success(.validHTTPS(URL(string: "https://example.com/playlist.m3u8")!))
        )
    }

    func testValidateNetworkURL_FlagsHTTP() {
        let result = URLValidator.validateNetworkURL("http://example.com/playlist.m3u")
        XCTAssertEqual(
            result,
            .success(.validInsecureHTTP(URL(string: "http://example.com/playlist.m3u")!))
        )
    }

    func testValidateNetworkURL_RejectsUnsafeSchemes() {
        for raw in ["file:///etc/passwd", "javascript:alert(1)", "data:text/plain,hi", ""] {
            if case .success = URLValidator.validateNetworkURL(raw) {
                XCTFail("Expected rejection for \(raw)")
            }
        }
    }

    func testValidateNetworkURL_RejectsLoopbackByDefault() {
        if case .success = URLValidator.validateNetworkURL("http://127.0.0.1:8080/live") {
            XCTFail("Expected loopback host to be rejected")
        }
    }

    func testLogRedactor_MasksUserInfoAndSensitiveQueryParams() {
        let url = URL(string: "https://alice:s3cr3t@example.com/get.php?username=alice&password=mypassword&type=m3u_plus&token=xyz")!
        let redacted = LogRedactor.redact(url: url)
        XCTAssertFalse(redacted.contains("s3cr3t"))
        XCTAssertFalse(redacted.contains("mypassword"))
        XCTAssertFalse(redacted.contains("xyz"))
        XCTAssertTrue(redacted.contains("REDACTED"))
        XCTAssertTrue(redacted.contains("type=m3u_plus"))
    }

    func testLogRedactor_RedactsURLInsideMessage() {
        let msg = "Failed fetching https://provider.example.com/live?password=secret123 due to timeout"
        let redacted = LogRedactor.redact(message: msg)
        XCTAssertFalse(redacted.contains("secret123"))
        XCTAssertTrue(redacted.contains("REDACTED"))
    }
}
