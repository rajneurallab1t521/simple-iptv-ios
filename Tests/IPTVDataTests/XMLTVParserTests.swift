import XCTest
import IPTVCore
import IPTVDomain
@testable import IPTVData

final class XMLTVParserTests: XCTestCase {
    private let playlistId = UUID(uuidString: "33333333-3333-3333-3333-333333333333")!

    func testParse_ValidXMLTVAndTimezoneNormalization() throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <tv>
          <channel id="news.1">
            <display-name>World News HD</display-name>
            <icon src="https://img.example.com/news.png" />
          </channel>
          <programme start="20261203120000 +0200" stop="20261203130000 +0200" channel="news.1">
            <title>Midday Report</title>
            <desc>Global headlines.</desc>
          </programme>
        </tv>
        """

        let result = try XMLTVParser.parse(data: Data(xml.utf8), playlistId: playlistId)
        XCTAssertEqual(result.channels.count, 1)
        XCTAssertEqual(result.programs.count, 1)

        let prog = try XCTUnwrap(result.programs.first)
        XCTAssertEqual(prog.title, "Midday Report")
        XCTAssertEqual(prog.description, "Global headlines.")

        // 12:00 +0200 == 10:00 UTC
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        XCTAssertEqual(cal.component(.hour, from: prog.startUTC), 10)
        XCTAssertEqual(cal.component(.hour, from: prog.endUTC), 11)
    }

    func testParse_XXEEntityDoesNotResolveExternalFile() throws {
        let xxeXML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE tv [
          <!ENTITY secret SYSTEM "file:///etc/passwd">
        ]>
        <tv>
          <channel id="ch1"><display-name>&secret;</display-name></channel>
        </tv>
        """

        let result = try XMLTVParser.parse(data: Data(xxeXML.utf8), playlistId: playlistId)
        let displayName = result.channels.first?.displayName ?? ""
        XCTAssertFalse(displayName.contains("root:"))
    }

    func testParse_EnforcesDocumentSizeLimit() {
        let limits = XMLTVParser.Limits(maxBytes: 32, maxPrograms: 100)
        let data = Data(repeating: 0x41, count: 64)
        XCTAssertThrowsError(try XMLTVParser.parse(data: data, playlistId: playlistId, limits: limits)) { error in
            guard case AppError.parsingLimitExceeded = error else {
                return XCTFail("Expected parsingLimitExceeded, got \(error)")
            }
        }
    }

    func testResolveEPGChannelId_TvgIdFirstThenNormalizedName() {
        let epgChannels = [
            EPGChannel(id: "epg.news", playlistId: playlistId, displayName: "World News"),
            EPGChannel(id: "epg.sports", playlistId: playlistId, displayName: "Sports Network HD")
        ]

        let byId = Channel(
            id: "1", playlistId: playlistId, providerId: "1",
            name: "Different Name", streamURL: URL(string: "https://example.com/1.m3u8")!,
            categoryId: "c1", categoryName: "News", tvgId: "epg.news"
        )
        XCTAssertEqual(XMLTVParser.resolveEPGChannelId(for: byId, epgChannels: epgChannels), "epg.news")

        let byName = Channel(
            id: "2", playlistId: playlistId, providerId: "2",
            name: "sports network hd!", streamURL: URL(string: "https://example.com/2.m3u8")!,
            categoryId: "c2", categoryName: "Sports", tvgId: nil
        )
        XCTAssertEqual(XMLTVParser.resolveEPGChannelId(for: byName, epgChannels: epgChannels), "epg.sports")
    }
}
