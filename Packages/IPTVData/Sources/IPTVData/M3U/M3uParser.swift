import Foundation
import IPTVCore
import IPTVDomain

/// Defensive, streaming-friendly M3U/M3U8 parser treating all playlist input as untrusted.
public struct M3uParser: Sendable {
    public struct Limits: Sendable {
        public let maxBytes: Int
        public let maxLineLength: Int
        public let maxItems: Int
        public let maxParseDurationSeconds: TimeInterval

        public init(
            maxBytes: Int = 50 * 1024 * 1024,          // 50 MB
            maxLineLength: Int = 64 * 1024,            // 64 KB
            maxItems: Int = 250_000,
            maxParseDurationSeconds: TimeInterval = 20.0
        ) {
            self.maxBytes = maxBytes
            self.maxLineLength = maxLineLength
            self.maxItems = maxItems
            self.maxParseDurationSeconds = maxParseDurationSeconds
        }

        public static let `default` = Limits()
    }

    public struct ParseResult: Equatable, Sendable {
        public let epgURL: URL?
        public let categories: [IPTVDomain.Category]
        public let channels: [Channel]
        public let skippedInvalidEntries: Int

        public init(
            epgURL: URL?,
            categories: [IPTVDomain.Category],
            channels: [Channel],
            skippedInvalidEntries: Int
        ) {
            self.epgURL = epgURL
            self.categories = categories
            self.channels = channels
            self.skippedInvalidEntries = skippedInvalidEntries
        }
    }

    private struct PendingMetadata {
        var displayName: String = ""
        var tvgId: String?
        var tvgName: String?
        var tvgLogo: URL?
        var groupTitle: String?
        var channelNumber: Int?
    }

    private let limits: Limits
    private let allowPrivateHosts: Bool

    public init(limits: Limits = .default, allowPrivateHosts: Bool = false) {
        self.limits = limits
        self.allowPrivateHosts = allowPrivateHosts
    }

    public func parse(data: Data, playlistId: UUID) throws -> ParseResult {
        guard data.count <= limits.maxBytes else {
            throw AppError.parsingLimitExceeded("File size \(data.count) bytes exceeds \(limits.maxBytes) bytes.")
        }

        let cleanData: Data
        if data.starts(with: [0xEF, 0xBB, 0xBF]) {
            cleanData = data.dropFirst(3)
        } else {
            cleanData = data
        }

        guard let text = String(data: cleanData, encoding: .utf8) ?? String(data: cleanData, encoding: .isoLatin1) else {
            throw AppError.unsupportedPlaylistStructure
        }

        return try parse(string: text, playlistId: playlistId)
    }

    public func parse(string: String, playlistId: UUID) throws -> ParseResult {
        let startTime = Date()
        var epgURL: URL?
        var pending: PendingMetadata?
        var currentExtGrp: String?

        var channels: [Channel] = []
        var seenChannelIDs = Set<String>()
        var categoryMap: [String: IPTVDomain.Category] = [:]
        var skippedInvalidEntries = 0
        var hasHeader = false

        let lines = string.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)

        for (index, rawSubsequence) in lines.enumerated() {
            if index % 500 == 0 {
                try Task.checkCancellation()
                if Date().timeIntervalSince(startTime) > limits.maxParseDurationSeconds {
                    throw AppError.parsingLimitExceeded("Parsing exceeded \(limits.maxParseDurationSeconds)s time limit.")
                }
            }

            let rawLine = String(rawSubsequence)
            guard rawLine.utf8.count <= limits.maxLineLength else {
                throw AppError.parsingLimitExceeded("Line \(index + 1) exceeds max length of \(limits.maxLineLength) bytes.")
            }

            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }

            if line.hasPrefix("#EXTM3U") {
                hasHeader = true
                if epgURL == nil {
                    let attrs = parseAttributes(from: line)
                    let rawEPG = attrs["url-tvg"] ?? attrs["x-tvg-url"]
                    if let rawEPG,
                       case .success(let validated) = URLValidator.validateNetworkURL(rawEPG, allowPrivateHosts: allowPrivateHosts) {
                        switch validated {
                        case .validHTTPS(let url), .validInsecureHTTP(let url):
                            epgURL = url
                        }
                    }
                }
                continue
            }

            if line.hasPrefix("#EXTINF:") {
                pending = parseExtInf(line)
                continue
            }

            if line.hasPrefix("#EXTGRP:") {
                let grp = String(line.dropFirst("#EXTGRP:".count)).trimmingCharacters(in: .whitespacesAndNewlines)
                if !grp.isEmpty {
                    currentExtGrp = grp
                    if pending != nil && (pending?.groupTitle?.isEmpty ?? true) {
                        pending?.groupTitle = grp
                    }
                }
                continue
            }

            // Treat #EXTVLCOPT and all other # comments as inert metadata
            if line.hasPrefix("#") {
                continue
            }

            // Stream URL line
            guard case .success(let validatedStream) = URLValidator.validateNetworkURL(line, allowPrivateHosts: allowPrivateHosts) else {
                skippedInvalidEntries += 1
                pending = nil
                continue
            }

            let streamURL: URL
            switch validatedStream {
            case .validHTTPS(let url), .validInsecureHTTP(let url):
                streamURL = url
            }

            guard channels.count < limits.maxItems else {
                throw AppError.parsingLimitExceeded("Item count exceeds limit of \(limits.maxItems).")
            }

            let meta = pending ?? PendingMetadata()
            pending = nil

            let groupName = (meta.groupTitle?.isEmpty == false ? meta.groupTitle! : (currentExtGrp ?? "Uncategorized"))
            let categoryId = "\(playlistId.uuidString)::\(normalizedSlug(groupName))"

            if categoryMap[categoryId] == nil {
                categoryMap[categoryId] = IPTVDomain.Category(
                    id: categoryId,
                    playlistId: playlistId,
                    type: .live,
                    name: groupName,
                    sortOrder: categoryMap.count
                )
            }

            let displayName: String
            if !meta.displayName.isEmpty {
                displayName = meta.displayName
            } else if let tvgName = meta.tvgName, !tvgName.isEmpty {
                displayName = tvgName
            } else {
                displayName = streamURL.lastPathComponent.isEmpty ? "Channel \(channels.count + 1)" : streamURL.lastPathComponent
            }

            let baseProviderId = (meta.tvgId?.isEmpty == false ? meta.tvgId! : "\(displayName)::\(streamURL.absoluteString)")
            var uniqueId = "\(playlistId.uuidString)::ch::\(baseProviderId)"
            if seenChannelIDs.contains(uniqueId) {
                uniqueId = "\(uniqueId)#\(channels.count + 1)"
            }
            seenChannelIDs.insert(uniqueId)

            let channel = Channel(
                id: uniqueId,
                playlistId: playlistId,
                providerId: baseProviderId,
                name: displayName,
                streamURL: streamURL,
                logoURL: meta.tvgLogo,
                categoryId: categoryId,
                categoryName: groupName,
                tvgId: meta.tvgId,
                number: meta.channelNumber,
                sortOrder: channels.count
            )
            channels.append(channel)
        }

        if !hasHeader && channels.isEmpty && skippedInvalidEntries == 0 {
            throw AppError.emptyPlaylist
        }
        if channels.isEmpty && skippedInvalidEntries == 0 {
            throw AppError.emptyPlaylist
        }

        let sortedCategories = categoryMap.values.sorted { $0.sortOrder < $1.sortOrder }
        return ParseResult(
            epgURL: epgURL,
            categories: sortedCategories,
            channels: channels,
            skippedInvalidEntries: skippedInvalidEntries
        )
    }

    // MARK: - Helpers

    private func parseExtInf(_ line: String) -> PendingMetadata {
        // Format: #EXTINF:<duration> [key="value" ...],<displayName>
        let body = String(line.dropFirst("#EXTINF:".count))
        let (headerPart, titlePart) = splitHeaderAndTitle(body)
        let attrs = parseAttributes(from: headerPart)

        var meta = PendingMetadata()
        meta.displayName = titlePart.trimmingCharacters(in: .whitespacesAndNewlines)
        meta.tvgId = nonEmpty(attrs["tvg-id"])
        meta.tvgName = nonEmpty(attrs["tvg-name"])
        meta.groupTitle = nonEmpty(attrs["group-title"])

        if let chNoStr = nonEmpty(attrs["tvg-chno"]), let chNo = Int(chNoStr) {
            meta.channelNumber = chNo
        }
        if let rawLogo = nonEmpty(attrs["tvg-logo"]),
           case .success(let validatedLogo) = URLValidator.validateNetworkURL(rawLogo, allowPrivateHosts: allowPrivateHosts) {
            switch validatedLogo {
            case .validHTTPS(let url), .validInsecureHTTP(let url):
                meta.tvgLogo = url
            }
        }
        return meta
    }

    private func splitHeaderAndTitle(_ body: String) -> (String, String) {
        var inQuotes = false
        for idx in body.indices {
            let ch = body[idx]
            if ch == "\"" {
                inQuotes.toggle()
            } else if ch == "," && !inQuotes {
                let header = String(body[..<idx])
                let nextIdx = body.index(after: idx)
                let title = nextIdx < body.endIndex ? String(body[nextIdx...]) : ""
                return (header, title)
            }
        }
        return (body, "")
    }

    private func parseAttributes(from text: String) -> [String: String] {
        var result: [String: String] = [:]
        // Matches key="value" or key=value
        let pattern = #"([A-Za-z0-9_-]+)=("([^"]*)"|([^\s,]*))"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return result
        }
        let nsText = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: nsText.length))
        for match in matches {
            let key = nsText.substring(with: match.range(at: 1)).lowercased()
            let quotedRange = match.range(at: 3)
            let unquotedRange = match.range(at: 4)
            let value: String
            if quotedRange.location != NSNotFound {
                value = nsText.substring(with: quotedRange)
            } else if unquotedRange.location != NSNotFound {
                value = nsText.substring(with: unquotedRange)
            } else {
                value = ""
            }
            result[key] = value
        }
        return result
    }

    private func nonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }

    private func normalizedSlug(_ value: String) -> String {
        let lower = value.lowercased()
        let allowed = lower.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? Character($0) : "-" }
        return String(allowed)
    }
}
