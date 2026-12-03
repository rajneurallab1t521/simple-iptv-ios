import Foundation
import IPTVCore
import IPTVDomain

/// Imports and refreshes M3U/M3U8 playlists from remote URLs or local files.
public actor M3uPlaylistImporter {
    private let httpClient: SafeHTTPClient
    private let parser: M3uParser
    private let credentialStore: any CredentialStore
    private let playlistRepository: any PlaylistRepository
    private let catalogueRepository: any CatalogueRepository

    public init(
        httpClient: SafeHTTPClient,
        parser: M3uParser = M3uParser(),
        credentialStore: any CredentialStore,
        playlistRepository: any PlaylistRepository,
        catalogueRepository: any CatalogueRepository
    ) {
        self.httpClient = httpClient
        self.parser = parser
        self.credentialStore = credentialStore
        self.playlistRepository = playlistRepository
        self.catalogueRepository = catalogueRepository
    }

    public func importFromURL(
        displayName: String,
        rawURL: String,
        allowInsecureHTTP: Bool = false
    ) async throws -> (playlist: Playlist, channelCount: Int, skippedInvalidEntries: Int) {
        let validation = URLValidator.validateNetworkURL(rawURL)
        let validatedURL: URL
        switch validation {
        case .failure(let error):
            throw error
        case .success(.validHTTPS(let url)):
            validatedURL = url
        case .success(.validInsecureHTTP(let url)):
            guard allowInsecureHTTP else {
                throw AppError.insecureHTTPRequiresConfirmation(url)
            }
            validatedURL = url
        }

        let (data, _) = try await httpClient.fetchData(from: validatedURL)
        let playlistId = UUID()
        let parsed = try parser.parse(data: data, playlistId: playlistId)

        let credRef = PlaylistCredentialReference(key: "playlist-\(playlistId.uuidString)")
        try await credentialStore.saveSecret(.m3uURL(url: validatedURL), for: credRef)

        let now = Date()
        let trimmedName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let playlist = Playlist(
            id: playlistId,
            displayName: trimmedName.isEmpty ? (validatedURL.host ?? "M3U Playlist") : trimmedName,
            sourceType: .m3uURL,
            credentialRef: credRef,
            epgURL: parsed.epgURL,
            allowVodDownloads: false,
            status: .connected,
            lastRefreshAt: now,
            createdAt: now,
            updatedAt: now
        )

        do {
            try await playlistRepository.savePlaylist(playlist)
            try await catalogueRepository.replaceCatalogue(
                playlistId: playlist.id,
                categories: parsed.categories,
                channels: parsed.channels,
                movies: [],
                series: []
            )
        } catch {
            try? await credentialStore.deleteSecret(for: credRef)
            throw error
        }

        return (playlist, parsed.channels.count, parsed.skippedInvalidEntries)
    }

    public func importFromLocalData(
        displayName: String,
        filename: String,
        data: Data
    ) async throws -> (playlist: Playlist, channelCount: Int, skippedInvalidEntries: Int) {
        let playlistId = UUID()
        let parsed = try parser.parse(data: data, playlistId: playlistId)

        let credRef = PlaylistCredentialReference(key: "playlist-\(playlistId.uuidString)")
        try await credentialStore.saveSecret(.m3uLocal(bookmarkOrFilename: filename), for: credRef)

        let now = Date()
        let trimmedName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let playlist = Playlist(
            id: playlistId,
            displayName: trimmedName.isEmpty ? filename : trimmedName,
            sourceType: .m3uLocal,
            credentialRef: credRef,
            epgURL: parsed.epgURL,
            allowVodDownloads: false,
            status: .connected,
            lastRefreshAt: now,
            createdAt: now,
            updatedAt: now
        )

        do {
            try await playlistRepository.savePlaylist(playlist)
            try await catalogueRepository.replaceCatalogue(
                playlistId: playlist.id,
                categories: parsed.categories,
                channels: parsed.channels,
                movies: [],
                series: []
            )
        } catch {
            try? await credentialStore.deleteSecret(for: credRef)
            throw error
        }

        return (playlist, parsed.channels.count, parsed.skippedInvalidEntries)
    }

    /// Refreshes a remote M3U playlist. Preserves the last known-good catalogue if fetching or parsing fails.
    public func refresh(playlist: Playlist) async throws -> (playlist: Playlist, channelCount: Int) {
        guard playlist.sourceType == .m3uURL else {
            throw AppError.unsupportedPlaylistStructure
        }
        guard let secret = try await credentialStore.loadSecret(for: playlist.credentialRef),
              case .m3uURL(let url) = secret else {
            var updated = playlist
            updated.status = .needsAttention
            updated.updatedAt = Date()
            try? await playlistRepository.savePlaylist(updated)
            throw AppError.authenticationFailed
        }

        do {
            let (data, _) = try await httpClient.fetchData(from: url)
            let parsed = try parser.parse(data: data, playlistId: playlist.id)

            var updated = playlist
            updated.epgURL = parsed.epgURL ?? playlist.epgURL
            updated.status = .connected
            updated.lastRefreshAt = Date()
            updated.updatedAt = Date()

            try await playlistRepository.savePlaylist(updated)
            try await catalogueRepository.replaceCatalogue(
                playlistId: updated.id,
                categories: parsed.categories,
                channels: parsed.channels,
                movies: [],
                series: []
            )
            return (updated, parsed.channels.count)
        } catch {
            var failed = playlist
            failed.status = .needsAttention
            failed.updatedAt = Date()
            try? await playlistRepository.savePlaylist(failed)
            throw error
        }
    }
}
