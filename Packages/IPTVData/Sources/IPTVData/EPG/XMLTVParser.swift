import Foundation
import IPTVCore
import IPTVDomain

/// Streaming, XXE-safe XMLTV parser with document-size limits and UTC timestamp normalization.
public final class XMLTVParser: NSObject, XMLParserDelegate {
    public struct Limits: Sendable {
        public let maxBytes: Int
        public let maxPrograms: Int

        public init(maxBytes: Int = 50 * 1024 * 1024, maxPrograms: Int = 500_000) {
            self.maxBytes = maxBytes
            self.maxPrograms = maxPrograms
        }

        public static let `default` = Limits()
    }

    public struct ParseResult: Equatable, Sendable {
        public let channels: [EPGChannel]
        public let programs: [EPGProgram]
    }

    private let playlistId: UUID
    private let limits: Limits

    private var channels: [EPGChannel] = []
    private var programs: [EPGProgram] = []

    private var currentElement = ""
    private var currentChannelId: String?
    private var currentChannelName = ""
    private var currentChannelIcon: URL?

    private var currentProgramChannelId: String?
    private var currentProgramStart: Date?
    private var currentProgramEnd: Date?
    private var currentProgramTitle = ""
    private var currentProgramDesc = ""
    private var limitError: AppError?

    private init(playlistId: UUID, limits: Limits) {
        self.playlistId = playlistId
        self.limits = limits
    }

    public static func parse(
        data: Data,
        playlistId: UUID,
        limits: Limits = .default
    ) throws -> ParseResult {
        guard data.count <= limits.maxBytes else {
            throw AppError.parsingLimitExceeded("XMLTV size \(data.count) bytes exceeds \(limits.maxBytes) bytes.")
        }

        let delegate = XMLTVParser(playlistId: playlistId, limits: limits)
        let xmlParser = XMLParser(data: data)
        // XXE protection: disable external entity resolution and DTD network access.
        xmlParser.shouldResolveExternalEntities = false
        xmlParser.shouldProcessNamespaces = false
        xmlParser.delegate = delegate

        let ok = xmlParser.parse()
        if let limitError = delegate.limitError {
            throw limitError
        }
        if !ok {
            throw AppError.epgUnavailable
        }
        return ParseResult(channels: delegate.channels, programs: delegate.programs)
    }

    /// Matches a Channel to an EPGChannel ID: `tvgId` first, then normalized name fallback.
    public static func resolveEPGChannelId(for channel: Channel, epgChannels: [EPGChannel]) -> String? {
        if let tvgId = channel.tvgId?.trimmingCharacters(in: .whitespacesAndNewlines), !tvgId.isEmpty {
            if let exact = epgChannels.first(where: { $0.id.caseInsensitiveCompare(tvgId) == .orderedSame }) {
                return exact.id
            }
        }
        let normalizedChannelName = normalizeName(channel.name)
        if let fallback = epgChannels.first(where: { normalizeName($0.displayName) == normalizedChannelName }) {
            return fallback.id
        }
        return nil
    }

    private static func normalizeName(_ name: String) -> String {
        name.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .joined()
    }

    // MARK: - XMLParserDelegate

    public func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        currentElement = elementName.lowercased()

        switch currentElement {
        case "channel":
            currentChannelId = attributeDict["id"]?.trimmingCharacters(in: .whitespacesAndNewlines)
            currentChannelName = ""
            currentChannelIcon = nil
        case "icon":
            if currentChannelId != nil,
               let src = attributeDict["src"],
               case .success(let validated) = URLValidator.validateNetworkURL(src) {
                switch validated {
                case .validHTTPS(let url), .validInsecureHTTP(let url):
                    currentChannelIcon = url
                }
            }
        case "programme":
            currentProgramChannelId = attributeDict["channel"]?.trimmingCharacters(in: .whitespacesAndNewlines)
            currentProgramStart = attributeDict["start"].flatMap(Self.parseXMLTVDate)
            currentProgramEnd = attributeDict["stop"].flatMap(Self.parseXMLTVDate)
            currentProgramTitle = ""
            currentProgramDesc = ""
        default:
            break
        }
    }

    public func parser(_ parser: XMLParser, foundCharacters string: String) {
        if currentChannelId != nil && currentElement == "display-name" {
            currentChannelName += string
        } else if currentProgramChannelId != nil {
            if currentElement == "title" {
                currentProgramTitle += string
            } else if currentElement == "desc" {
                currentProgramDesc += string
            }
        }
    }

    public func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        let closed = elementName.lowercased()
        if closed == "channel", let chId = currentChannelId, !chId.isEmpty {
            let name = currentChannelName.trimmingCharacters(in: .whitespacesAndNewlines)
            channels.append(
                EPGChannel(
                    id: chId,
                    playlistId: playlistId,
                    displayName: name.isEmpty ? chId : name,
                    iconURL: currentChannelIcon
                )
            )
            currentChannelId = nil
        } else if closed == "programme" {
            if programs.count >= limits.maxPrograms {
                limitError = .parsingLimitExceeded("XMLTV program count exceeds \(limits.maxPrograms).")
                parser.abortParsing()
                return
            }
            if let chId = currentProgramChannelId, !chId.isEmpty,
               let start = currentProgramStart,
               let end = currentProgramEnd,
               end > start {
                let title = currentProgramTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                let desc = currentProgramDesc.trimmingCharacters(in: .whitespacesAndNewlines)
                let progId = "\(playlistId.uuidString)::\(chId)::\(Int(start.timeIntervalSince1970))"
                programs.append(
                    EPGProgram(
                        id: progId,
                        playlistId: playlistId,
                        channelId: chId,
                        startUTC: start,
                        endUTC: end,
                        title: title.isEmpty ? "Untitled Program" : title,
                        description: desc.isEmpty ? nil : desc
                    )
                )
            }
            currentProgramChannelId = nil
            currentProgramStart = nil
            currentProgramEnd = nil
        }
        currentElement = ""
    }

    /// Parses standard XMLTV timestamps (`yyyyMMddHHmmss Z` or `yyyyMMddHHmmss` defaulting to UTC).
    public static func parseXMLTVDate(_ raw: String) -> Date? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let formatterWithOffset = DateFormatter()
        formatterWithOffset.locale = Locale(identifier: "en_US_POSIX")
        formatterWithOffset.timeZone = TimeZone(secondsFromGMT: 0)
        formatterWithOffset.dateFormat = "yyyyMMddHHmmss Z"
        if let date = formatterWithOffset.date(from: trimmed) {
            return date
        }

        let compactWithOffset = DateFormatter()
        compactWithOffset.locale = Locale(identifier: "en_US_POSIX")
        compactWithOffset.timeZone = TimeZone(secondsFromGMT: 0)
        compactWithOffset.dateFormat = "yyyyMMddHHmmssZ"
        if let date = compactWithOffset.date(from: trimmed) {
            return date
        }

        let noOffset = DateFormatter()
        noOffset.locale = Locale(identifier: "en_US_POSIX")
        noOffset.timeZone = TimeZone(secondsFromGMT: 0)
        noOffset.dateFormat = "yyyyMMddHHmmss"
        return noOffset.date(from: trimmed)
    }
}
