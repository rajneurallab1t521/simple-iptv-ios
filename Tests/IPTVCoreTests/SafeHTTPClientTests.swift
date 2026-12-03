import XCTest
@testable import IPTVCore

final class SafeHTTPClientTests: XCTestCase {
    func testSafeRedirectDelegate_SameOriginDetection() {
        let delegate = SafeRedirectDelegate()
        XCTAssertTrue(delegate.isSameOrigin(
            URL(string: "https://example.com/a")!,
            URL(string: "https://example.com:443/b")!
        ))
        XCTAssertFalse(delegate.isSameOrigin(
            URL(string: "https://example.com/a")!,
            URL(string: "https://other.example.com/b")!
        ))
        XCTAssertFalse(delegate.isSameOrigin(
            URL(string: "https://example.com/a")!,
            URL(string: "http://example.com/b")!
        ))
    }

    func testSafeRedirectDelegate_StripsAuthHeadersOnCrossOriginRedirect() {
        let delegate = SafeRedirectDelegate()
        let originalURL = URL(string: "https://origin.example.com/playlist.m3u")!
        let redirectURL = URL(string: "https://cdn.other.com/playlist.m3u")!

        let session = URLSession(configuration: .ephemeral)
        var origReq = URLRequest(url: originalURL)
        origReq.setValue("Bearer secret", forHTTPHeaderField: "Authorization")
        origReq.setValue("sid=123", forHTTPHeaderField: "Cookie")
        let task = session.dataTask(with: origReq)

        let httpResponse = HTTPURLResponse(url: originalURL, statusCode: 302, httpVersion: nil, headerFields: nil)!
        var newReq = URLRequest(url: redirectURL)
        newReq.setValue("Bearer secret", forHTTPHeaderField: "Authorization")
        newReq.setValue("sid=123", forHTTPHeaderField: "Cookie")

        let exp = expectation(description: "redirect")
        delegate.urlSession(session, task: task, willPerformHTTPRedirection: httpResponse, newRequest: newReq) { result in
            XCTAssertNotNil(result)
            XCTAssertNil(result?.value(forHTTPHeaderField: "Authorization"))
            XCTAssertNil(result?.value(forHTTPHeaderField: "Cookie"))
            exp.fulfill()
        }
        waitForExpectations(timeout: 2)
    }

    func testSafeRedirectDelegate_BlocksUnsafeSchemeRedirect() {
        let delegate = SafeRedirectDelegate()
        let originalURL = URL(string: "https://origin.example.com/playlist.m3u")!
        let fileURL = URL(string: "file:///etc/passwd")!

        let session = URLSession(configuration: .ephemeral)
        let task = session.dataTask(with: originalURL)
        let httpResponse = HTTPURLResponse(url: originalURL, statusCode: 302, httpVersion: nil, headerFields: nil)!
        let newReq = URLRequest(url: fileURL)

        let exp = expectation(description: "blocked-redirect")
        delegate.urlSession(session, task: task, willPerformHTTPRedirection: httpResponse, newRequest: newReq) { result in
            XCTAssertNil(result)
            exp.fulfill()
        }
        waitForExpectations(timeout: 2)
    }
}
