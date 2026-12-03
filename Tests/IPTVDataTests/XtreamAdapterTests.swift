import XCTest
import IPTVCore
import IPTVDomain
@testable import IPTVData

final class XtreamAdapterTests: XCTestCase {
    private func makeMockClient() -> SafeHTTPClient {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        return SafeHTTPClient(configuration: config)
    }

    func testImportAccount_MixedJSONTypesAndObjectMaps() async throws {
        MockURLProtocol.requestHandler = { req in
            let urlStr = req.url?.absoluteString ?? ""
            let body: String
            if !urlStr.contains("action=") {
                body = #"{"user_info":{"username":"alice","status":"Active","auth":"1"},"server_info":{"url":"provider.example.com"}}"#
            } else if urlStr.contains("action=get_live_categories") {
                body = #"[{"category_id":10,"category_name":"News"}]"#
            } else if urlStr.contains("action=get_live_streams") {
                body = #"{"0":{"num":"1","name":"World News","stream_id":101,"category_id":"10","epg_channel_id":"news.1"}}"#
            } else if urlStr.contains("action=get_vod_categories") {
                body = #"[{"category_id":"20","category_name":"Doc"}]"#
            } else if urlStr.contains("action=get_vod_streams") {
                body = #"[{"name":"Arctic","stream_id":"201","category_id":20,"container_extension":"mp4"}]"#
            } else if urlStr.contains("action=get_series_categories") {
                body = #"[{"category_id":30,"category_name":"Nature"}]"#
            } else if urlStr.contains("action=get_series") {
                body = #"[{"series_id":301,"name":"Deep Sea","category_id":"30"}]"#
            } else {
                body = #"[]"#
            }
            let resp = HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (resp, Data(body.utf8))
        }

        let container = try SwiftDataCatalogueStore.makeContainer(inMemory: true)
        let store = SwiftDataCatalogueStore(modelContainer: container)
        let importer = XtreamPlaylistImporter(
            apiClient: XtreamAPIClient(httpClient: makeMockClient()),
            credentialStore: InMemoryCredentialStore(),
            playlistRepository: store,
            catalogueRepository: store
        )

        let summary = try await importer.importAccount(
            displayName: "My Xtream",
            rawServerURL: "https://provider.example.com",
            username: "alice",
            password: "secret"
        )

        XCTAssertEqual(summary.channelCount, 1)
        XCTAssertEqual(summary.movieCount, 1)
        XCTAssertEqual(summary.seriesCount, 1)
        XCTAssertTrue(summary.warnings.isEmpty)
    }

    func testAuthenticate_RejectsAuthZero() async {
        MockURLProtocol.requestHandler = { req in
            let body = #"{"user_info":{"auth":0,"status":"Expired"}}"#
            let resp = HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (resp, Data(body.utf8))
        }

        let client = XtreamAPIClient(httpClient: makeMockClient())
        do {
            _ = try await client.authenticate(
                serverURL: URL(string: "https://provider.example.com")!,
                username: "alice",
                password: "bad"
            )
            XCTFail("Expected authenticationFailed")
        } catch let error as AppError {
            XCTAssertEqual(error, .authenticationFailed)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testFetchList_MapsHTTP429ToRateLimited() async {
        MockURLProtocol.requestHandler = { req in
            let resp = HTTPURLResponse(url: req.url!, statusCode: 429, httpVersion: nil, headerFields: nil)!
            return (resp, Data())
        }

        let client = XtreamAPIClient(httpClient: makeMockClient())
        do {
            let _: [XtreamCategoryDTO] = try await client.fetchList(
                serverURL: URL(string: "https://provider.example.com")!,
                username: "alice",
                password: "pw",
                action: "get_live_categories"
            )
            XCTFail("Expected rateLimited")
        } catch let error as AppError {
            XCTAssertEqual(error, .rateLimited)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }
}
