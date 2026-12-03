import XCTest
import IPTVCore
import IPTVDomain
@testable import IPTVData

final class MockURLProtocol: URLProtocol {
    static var requestHandler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.requestHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

final class M3uPlaylistImporterTests: XCTestCase {
    private func makeMockClient() -> SafeHTTPClient {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        return SafeHTTPClient(configuration: config)
    }

    func testImportFromURL_RequiresConfirmationForHTTP() async throws {
        let container = try SwiftDataCatalogueStore.makeContainer(inMemory: true)
        let store = SwiftDataCatalogueStore(modelContainer: container)
        let importer = M3uPlaylistImporter(
            httpClient: makeMockClient(),
            credentialStore: InMemoryCredentialStore(),
            playlistRepository: store,
            catalogueRepository: store
        )

        do {
            _ = try await importer.importFromURL(
                displayName: "Insecure",
                rawURL: "http://example.com/list.m3u",
                allowInsecureHTTP: false
            )
            XCTFail("Expected insecureHTTPRequiresConfirmation")
        } catch let error as AppError {
            guard case .insecureHTTPRequiresConfirmation = error else {
                return XCTFail("Unexpected error: \(error)")
            }
        }
    }

    func testImportAndRefresh_PreservesLastKnownGoodOnFailure() async throws {
        let container = try SwiftDataCatalogueStore.makeContainer(inMemory: true)
        let store = SwiftDataCatalogueStore(modelContainer: container)
        let credStore = InMemoryCredentialStore()

        let validM3U = """
        #EXTM3U
        #EXTINF:-1 tvg-id="ch1" group-title="News",Sample News
        https://stream.example.com/news.m3u8
        """
        MockURLProtocol.requestHandler = { req in
            let resp = HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (resp, Data(validM3U.utf8))
        }

        let importer = M3uPlaylistImporter(
            httpClient: makeMockClient(),
            credentialStore: credStore,
            playlistRepository: store,
            catalogueRepository: store
        )

        let imported = try await importer.importFromURL(
            displayName: "My Playlist",
            rawURL: "https://example.com/list.m3u",
            allowInsecureHTTP: false
        )
        XCTAssertEqual(imported.channelCount, 1)

        // Now simulate server 503 on refresh
        MockURLProtocol.requestHandler = { req in
            let resp = HTTPURLResponse(url: req.url!, statusCode: 503, httpVersion: nil, headerFields: nil)!
            return (resp, Data())
        }

        do {
            _ = try await importer.refresh(playlist: imported.playlist)
            XCTFail("Expected providerUnavailable on 503")
        } catch let error as AppError {
            XCTAssertEqual(error, .providerUnavailable(statusCode: 503))
        }

        // Verify previous catalogue is still intact
        let channels = try await store.fetchChannels(playlistId: imported.playlist.id, categoryId: nil, query: nil)
        XCTAssertEqual(channels.count, 1)
        XCTAssertEqual(channels.first?.name, "Sample News")
    }
}
