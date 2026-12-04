import Foundation
import IPTVCore
import IPTVDomain

/// Syncs Xtream Codes Live TV, VOD, Series, and on-demand Series episodes into SwiftData.
public actor XtreamPlaylistImporter {
    private let apiClient: XtreamAPIClient
    private let credentialStore: any CredentialStore
    private let playlistRepository: any PlaylistRepository
    private let catalogueRepository: any CatalogueRepository

    public struct SyncSummary: Equatable, Sendable {
        public let playlist: Playlist
        public let channelCount: Int
        public let movieCount: Int
        public let seriesCount: Int
        public let warnings: [String]
    }

    public init(
        apiClient: XtreamAPIClient,
        credentialStore: any CredentialStore,
        playlistRepository: any PlaylistRepository,
        catalogueRepository: any CatalogueRepository
    ) {
        self.apiClient = apiClient
        self.credentialStore = credentialStore
        self.playlistRepository = playlistRepository
        self.catalogueRepository = catalogueRepository
    }

    public func importAccount(
        displayName: String,
        rawServerURL: String,
        username: String,
        password: String,
        allowInsecureHTTP: Bool = false
    ) async throws -> SyncSummary {
        let trimmedUser = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedUser.isEmpty, !password.isEmpty else {
            throw AppError.authenticationFailed
        }

        let serverURL: URL
        switch URLValidator.validateNetworkURL(rawServerURL) {
        case .failure(let error):
            throw error
        case .success(.validHTTPS(let url)):
            serverURL = url
        case .success(.validInsecureHTTP(let url)):
            guard allowInsecureHTTP else {
                throw AppError.insecureHTTPRequiresConfirmation(url)
            }
            serverURL = url
        }

        _ = try await apiClient.authenticate(serverURL: serverURL, username: trimmedUser, password: password)

        let playlistId = UUID()
        let credRef = PlaylistCredentialReference(key: "playlist-\(playlistId.uuidString)")
        let secret = PlaylistSecret.xtream(serverURL: serverURL, username: trimmedUser, password: password)
        try await credentialStore.saveSecret(secret, for: credRef)

        do {
            let sync = try await fetchAndMapCatalogue(
                playlistId: playlistId,
                serverURL: serverURL,
                username: trimmedUser,
                password: password
            )

            let now = Date()
            let trimmedName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
            let xmltvURL = await apiClient.buildXMLTVURL(serverURL: serverURL, username: trimmedUser, password: password)

            let playlist = Playlist(
                id: playlistId,
                displayName: trimmedName.isEmpty ? (serverURL.host ?? "Xtream Account") : trimmedName,
                sourceType: .xtream,
                credentialRef: credRef,
                epgURL: xmltvURL,
                status: .connected,
                lastRefreshAt: now,
                createdAt: now,
                updatedAt: now
            )

            try await playlistRepository.savePlaylist(playlist)
            try await catalogueRepository.replaceCatalogue(
                playlistId: playlist.id,
                categories: sync.categories,
                channels: sync.channels,
                movies: sync.movies,
                series: sync.series
            )

            return SyncSummary(
                playlist: playlist,
                channelCount: sync.channels.count,
                movieCount: sync.movies.count,
                seriesCount: sync.series.count,
                warnings: sync.warnings
            )
        } catch {
            try? await credentialStore.deleteSecret(for: credRef)
            throw error
        }
    }

    public func refresh(playlist: Playlist) async throws -> SyncSummary {
        guard playlist.sourceType == .xtream else {
            throw AppError.unsupportedPlaylistStructure
        }
        guard let secret = try await credentialStore.loadSecret(for: playlist.credentialRef),
              case .xtream(let serverURL, let username, let password) = secret else {
            var failed = playlist
            failed.status = .needsAttention
            failed.updatedAt = Date()
            try? await playlistRepository.savePlaylist(failed)
            throw AppError.authenticationFailed
        }

        do {
            _ = try await apiClient.authenticate(serverURL: serverURL, username: username, password: password)
            let sync = try await fetchAndMapCatalogue(
                playlistId: playlist.id,
                serverURL: serverURL,
                username: username,
                password: password
            )

            var updated = playlist
            updated.status = .connected
            updated.lastRefreshAt = Date()
            updated.updatedAt = Date()
            try await playlistRepository.savePlaylist(updated)
            try await catalogueRepository.replaceCatalogue(
                playlistId: updated.id,
                categories: sync.categories,
                channels: sync.channels,
                movies: sync.movies,
                series: sync.series
            )

            return SyncSummary(
                playlist: updated,
                channelCount: sync.channels.count,
                movieCount: sync.movies.count,
                seriesCount: sync.series.count,
                warnings: sync.warnings
            )
        } catch {
            var failed = playlist
            failed.status = .needsAttention
            failed.updatedAt = Date()
            try? await playlistRepository.savePlaylist(failed)
            throw error
        }
    }

    public func fetchAndStoreSeriesEpisodes(playlist: Playlist, series: Series) async throws -> [Episode] {
        guard let secret = try await credentialStore.loadSecret(for: playlist.credentialRef),
              case .xtream(let serverURL, let username, let password) = secret else {
            throw AppError.authenticationFailed
        }

        let info = try await apiClient.fetchSeriesInfo(
            serverURL: serverURL,
            username: username,
            password: password,
            seriesId: series.providerId
        )

        var mappedEpisodes: [Episode] = []
        for (seasonKey, dtos) in info.episodesBySeason {
            let fallbackSeason = Int(seasonKey) ?? 1
            for dto in dtos {
                guard let epId = dto.id?.value, !epId.isEmpty else { continue }
                let ext = dto.containerExtension ?? "mp4"
                guard let streamURL = await apiClient.buildStreamURL(
                    serverURL: serverURL,
                    username: username,
                    password: password,
                    kind: "series",
                    streamId: epId,
                    fileExtension: ext
                ) else { continue }

                let seasonNum = dto.season?.value ?? fallbackSeason
                let epNum = dto.episodeNum?.value ?? (mappedEpisodes.count + 1)
                let title = (dto.title?.isEmpty == false ? dto.title! : "Episode \(epNum)")

                mappedEpisodes.append(
                    Episode(
                        id: "\(playlist.id.uuidString)::ep::\(epId)",
                        seriesId: series.id,
                        seasonNumber: seasonNum,
                        episodeNumber: epNum,
                        title: title,
                        streamURL: streamURL
                    )
                )
            }
        }

        let sorted = mappedEpisodes.sorted {
            ($0.seasonNumber, $0.episodeNumber) < ($1.seasonNumber, $1.episodeNumber)
        }
        try await catalogueRepository.replaceEpisodes(seriesId: series.id, episodes: sorted)
        return sorted
    }

    // MARK: - Private Mapping

    private struct MappedCatalogue {
        let categories: [IPTVDomain.Category]
        let channels: [Channel]
        let movies: [Movie]
        let series: [Series]
        let warnings: [String]
    }

    private func fetchAndMapCatalogue(
        playlistId: UUID,
        serverURL: URL,
        username: String,
        password: String
    ) async throws -> MappedCatalogue {
        var warnings: [String] = []
        var categories: [IPTVDomain.Category] = []

        // Live
        let liveCats: [XtreamCategoryDTO] = (try? await apiClient.fetchList(
            serverURL: serverURL, username: username, password: password, action: "get_live_categories"
        )) ?? []
        let liveStreams: [XtreamLiveStreamDTO] = try await apiClient.fetchList(
            serverURL: serverURL, username: username, password: password, action: "get_live_streams"
        )

        let liveCatMap = mapCategories(liveCats, playlistId: playlistId, type: .live, out: &categories)
        var channels: [Channel] = []
        for (idx, dto) in liveStreams.enumerated() {
            guard let streamIdInt = dto.streamId?.value else { continue }
            let streamId = String(streamIdInt)
            guard let streamURL = await apiClient.buildStreamURL(
                serverURL: serverURL,
                username: username,
                password: password,
                kind: "live",
                streamId: streamId,
                fileExtension: "m3u8"
            ) else { continue }

            let catKey = dto.categoryId?.value ?? "uncategorized"
            let catName = liveCatMap[catKey] ?? "Uncategorized"
            channels.append(
                Channel(
                    id: "\(playlistId.uuidString)::ch::\(streamId)",
                    playlistId: playlistId,
                    providerId: streamId,
                    name: dto.name ?? "Channel \(streamId)",
                    streamURL: streamURL,
                    logoURL: safeOptionalURL(dto.streamIcon),
                    categoryId: "\(playlistId.uuidString)::live::\(catKey)",
                    categoryName: catName,
                    tvgId: dto.epgChannelId,
                    number: dto.num?.value,
                    addedAt: parseProviderDate(dto.added?.value),
                    sortOrder: idx
                )
            )
        }

        // VOD (graceful warning if subset fails)
        var movies: [Movie] = []
        do {
            let vodCats: [XtreamCategoryDTO] = (try? await apiClient.fetchList(
                serverURL: serverURL, username: username, password: password, action: "get_vod_categories"
            )) ?? []
            let vodStreams: [XtreamVODStreamDTO] = try await apiClient.fetchList(
                serverURL: serverURL, username: username, password: password, action: "get_vod_streams"
            )
            let vodCatMap = mapCategories(vodCats, playlistId: playlistId, type: .movie, out: &categories)
            for (idx, dto) in vodStreams.enumerated() {
                guard let streamIdInt = dto.streamId?.value else { continue }
                let streamId = String(streamIdInt)
                let ext = dto.containerExtension ?? "mp4"
                guard let streamURL = await apiClient.buildStreamURL(
                    serverURL: serverURL,
                    username: username,
                    password: password,
                    kind: "movie",
                    streamId: streamId,
                    fileExtension: ext
                ) else { continue }

                let catKey = dto.categoryId?.value ?? "uncategorized"
                let catName = vodCatMap[catKey] ?? "Movies"
                movies.append(
                    Movie(
                        id: "\(playlistId.uuidString)::mov::\(streamId)",
                        playlistId: playlistId,
                        providerId: streamId,
                        name: dto.name ?? "Movie \(streamId)",
                        streamURL: streamURL,
                        posterURL: safeOptionalURL(dto.streamIcon),
                        categoryId: "\(playlistId.uuidString)::movie::\(catKey)",
                        categoryName: catName,
                        plot: dto.plot,
                        year: dto.releaseDate,
                        genre: dto.genre,
                        addedAt: parseProviderDate(dto.added?.value, fallback: dto.releaseDate),
                        sortOrder: idx
                    )
                )
            }
        } catch {
            warnings.append("Movies could not be loaded from this provider.")
        }

        // Series (graceful warning if subset fails)
        var seriesList: [Series] = []
        do {
            let seriesCats: [XtreamCategoryDTO] = (try? await apiClient.fetchList(
                serverURL: serverURL, username: username, password: password, action: "get_series_categories"
            )) ?? []
            let seriesDTOs: [XtreamSeriesDTO] = try await apiClient.fetchList(
                serverURL: serverURL, username: username, password: password, action: "get_series"
            )
            let seriesCatMap = mapCategories(seriesCats, playlistId: playlistId, type: .series, out: &categories)
            for (idx, dto) in seriesDTOs.enumerated() {
                guard let seriesIdInt = dto.seriesId?.value else { continue }
                let seriesId = String(seriesIdInt)
                let catKey = dto.categoryId?.value ?? "uncategorized"
                let catName = seriesCatMap[catKey] ?? "Series"
                seriesList.append(
                    Series(
                        id: "\(playlistId.uuidString)::ser::\(seriesId)",
                        playlistId: playlistId,
                        providerId: seriesId,
                        name: dto.name ?? "Series \(seriesId)",
                        posterURL: safeOptionalURL(dto.cover),
                        categoryId: "\(playlistId.uuidString)::series::\(catKey)",
                        categoryName: catName,
                        plot: dto.plot,
                        year: dto.releaseDate,
                        genre: dto.genre,
                        addedAt: parseProviderDate(dto.lastModified?.value, fallback: dto.releaseDate),
                        sortOrder: idx
                    )
                )
            }
        } catch {
            warnings.append("Series could not be loaded from this provider.")
        }

        return MappedCatalogue(
            categories: categories,
            channels: channels,
            movies: movies,
            series: seriesList,
            warnings: warnings
        )
    }

    private func mapCategories(
        _ dtos: [XtreamCategoryDTO],
        playlistId: UUID,
        type: ContentType,
        out: inout [IPTVDomain.Category]
    ) -> [String: String] {
        var map: [String: String] = [:]
        for (idx, dto) in dtos.enumerated() {
            guard let id = dto.categoryId?.value, !id.isEmpty else { continue }
            let name = dto.categoryName ?? "Category \(id)"
            map[id] = name
            out.append(
                IPTVDomain.Category(
                    id: "\(playlistId.uuidString)::\(type.rawValue)::\(id)",
                    playlistId: playlistId,
                    type: type,
                    name: name,
                    sortOrder: idx
                )
            )
        }
        return map
    }

    private func parseProviderDate(_ primary: String?, fallback: String? = nil) -> Date? {
        for raw in [primary, fallback] {
            guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !trimmed.isEmpty else {
                continue
            }
            if let epoch = TimeInterval(trimmed), epoch > 0 {
                let seconds = epoch > 10_000_000_000 ? epoch / 1000.0 : epoch
                return Date(timeIntervalSince1970: seconds)
            }
            if let iso = Self.isoFormatter.date(from: trimmed) {
                return iso
            }
            for formatter in Self.dateFormatters {
                if let parsed = formatter.date(from: trimmed) {
                    return parsed
                }
            }
        }
        return nil
    }

    private static let isoFormatter = ISO8601DateFormatter()
    private static let dateFormatters: [DateFormatter] = {
        ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd"].map { format in
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = TimeZone(secondsFromGMT: 0)
            f.dateFormat = format
            return f
        }
    }()

    private func safeOptionalURL(_ raw: String?) -> URL? {
        guard let raw, case .success(let validated) = URLValidator.validateNetworkURL(raw) else {
            return nil
        }
        switch validated {
        case .validHTTPS(let url), .validInsecureHTTP(let url):
            return url
        }
    }
}
