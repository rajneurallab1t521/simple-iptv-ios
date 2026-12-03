import XCTest
import IPTVCore
import IPTVDomain
@testable import IPTVData

final class M3uParserTests: XCTestCase {
    private let playlistId = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!

    func testParse_ValidPlaylistWithBOMAndCRLFAndQuotedAttributes() throws {
        let raw = "\u{FEFF}#EXTM3U url-tvg=\"https://epg.example.com/guide.xml\"\r\n" +
            "#EXTINF:-1 tvg-id=\"news.1\" tvg-name=\"News One\" tvg-logo=\"https://img.example.com/1.png\" group-title=\"World, News\" tvg-chno=\"10\",World News HD\r\n" +
            "#EXTVLCOPT:http-user-agent=IgnoreMe\r\n" +
            "https://stream.example.com/live/news.m3u8\r\n"

        let data = Data(raw.utf8)
        let result = try M3uParser().parse(data: data, playlistId: playlistId)

        XCTAssertEqual(result.epgURL, URL(string: "https://epg.example.com/guide.xml"))
        XCTAssertEqual(result.categories.map(\.name), ["World, News"])
        XCTAssertEqual(result.channels.count, 1)

        let ch = try XCTUnwrap(result.channels.first)
        XCTAssertEqual(ch.name, "World News HD")
        XCTAssertEqual(ch.tvgId, "news.1")
        XCTAssertEqual(ch.number, 10)
        XCTAssertEqual(ch.logoURL, URL(string: "https://img.example.com/1.png"))
        XCTAssertEqual(ch.categoryName, "World, News")
    }

    func testParse_UsesExtGrpFallbackAndDeduplicatesIds() throws {
        let raw = """
        #EXTM3U
        #EXTGRP:Sports
        #EXTINF:-1 tvg-id="dup",Channel A
        https://stream.example.com/a.m3u8
        #EXTINF:-1 tvg-id="dup",Channel B
        https://stream.example.com/b.m3u8
        """

        let result = try M3uParser().parse(string: raw, playlistId: playlistId)
        XCTAssertEqual(result.channels.count, 2)
        XCTAssertNotEqual(result.channels[0].id, result.channels[1].id)
        XCTAssertEqual(result.channels[0].categoryName, "Sports")
    }

    func testParse_SkipsUnsafeSchemes() throws {
        let raw = """
        #EXTM3U
        #EXTINF:-1,Bad File
        file:///etc/passwd
        #EXTINF:-1,Bad JS
        javascript:alert(1)
        #EXTINF:-1,Good Stream
        https://stream.example.com/good.m3u8
        """

        let result = try M3uParser().parse(string: raw, playlistId: playlistId)
        XCTAssertEqual(result.channels.count, 1)
        XCTAssertEqual(result.skippedInvalidEntries, 2)
        XCTAssertEqual(result.channels.first?.name, "Good Stream")
    }

    func testParse_EnforcesItemLimit() {
        let parser = M3uParser(limits: .init(maxBytes: 10_000_000, maxLineLength: 4096, maxItems: 2, maxParseDurationSeconds: 10))
        let raw = """
        #EXTM3U
        #EXTINF:-1,One
        https://stream.example.com/1.m3u8
        #EXTINF:-1,Two
        https://stream.example.com/2.m3u8
        #EXTINF:-1,Three
        https://stream.example.com/3.m3u8
        """

        XCTAssertThrowsError(try parser.parse(string: raw, playlistId: playlistId)) { error in
            guard case AppError.parsingLimitExceeded = error else {
                return XCTFail("Expected parsingLimitExceeded, got \(error)")
            }
        }
    }

    func testParse_EmptyPlaylistThrows() {
        XCTAssertThrowsError(try M3uParser().parse(string: "#EXTM3U\n", playlistId: playlistId)) { error in
            XCTAssertEqual(error as? AppError, .emptyPlaylist)
        }
    }
}
