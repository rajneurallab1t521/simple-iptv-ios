import Foundation
import IPTVCore
import IPTVDomain

/// Downloads and persists XMLTV EPG data off the main actor.
public actor EPGSyncService {
    private let httpClient: SafeHTTPClient
    private let epgRepository: any EPGRepository

    public init(httpClient: SafeHTTPClient, epgRepository: any EPGRepository) {
        self.httpClient = httpClient
        self.epgRepository = epgRepository
    }

    public func syncEPG(for playlist: Playlist) async throws -> (channelCount: Int, programCount: Int) {
        guard let epgURL = playlist.epgURL else {
            throw AppError.epgUnavailable
        }
        let (data, _) = try await httpClient.fetchData(from: epgURL)
        let parsed = try XMLTVParser.parse(data: data, playlistId: playlist.id)
        try await epgRepository.replaceEPG(
            playlistId: playlist.id,
            channels: parsed.channels,
            programs: parsed.programs
        )
        return (parsed.channels.count, parsed.programs.count)
    }
}
