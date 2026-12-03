import XCTest
import IPTVCore
import IPTVDomain
@testable import IPTVData

final class PersistenceAndCredentialTests: XCTestCase {
    func testInMemoryCredentialStore_RoundtripAndDelete() async throws {
        let store = InMemoryCredentialStore()
        let ref = PlaylistCredentialReference(key: "xtream-1")
        let secret = PlaylistSecret.xtream(
            serverURL: URL(string: "https://provider.example.com")!,
            username: "alice",
            password: "secret-password"
        )

        try await store.saveSecret(secret, for: ref)
        let loaded = try await store.loadSecret(for: ref)
        XCTAssertEqual(loaded, secret)

        try await store.deleteSecret(for: ref)
        let afterDelete = try await store.loadSecret(for: ref)
        XCTAssertNil(afterDelete)
    }

    func testPreferencesStore_ClampsInvalidValues() async {
        let suiteName = "com.simpleiptv.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = UserDefaultsPreferencesStore(defaults: defaults)
        var prefs = await store.load()
        XCTAssertEqual(prefs.seekIncrementSeconds, 10)
        XCTAssertTrue(prefs.wifiOnlyDownloads)

        prefs.seekIncrementSeconds = 999
        prefs.epgRefreshIntervalHours = 0
        prefs.wifiOnlyDownloads = false
        await store.save(prefs)

        let reloaded = await store.load()
        XCTAssertEqual(reloaded.seekIncrementSeconds, 10)
        XCTAssertEqual(reloaded.epgRefreshIntervalHours, 1)
        XCTAssertFalse(reloaded.wifiOnlyDownloads)
    }

    func testSwiftDataCatalogueStore_SaveQueryAndCascadeDelete() async throws {
        let container = try SwiftDataCatalogueStore.makeContainer(inMemory: true)
        let store = SwiftDataCatalogueStore(modelContainer: container)

        let playlistId = UUID()
        let playlist = Playlist(
            id: playlistId,
            displayName: "Test M3U",
            sourceType: .m3uURL,
            credentialRef: PlaylistCredentialReference(key: "cred-\(playlistId.uuidString)"),
            allowVodDownloads: false
        )
        try await store.savePlaylist(playlist)

        let category = IPTVDomain.Category(id: "cat-1", playlistId: playlistId, type: .live, name: "News", sortOrder: 1)
        let channel = Channel(
            id: "ch-1",
            playlistId: playlistId,
            providerId: "1",
            name: "World News",
            streamURL: URL(string: "https://example.com/news.m3u8")!,
            categoryId: "cat-1",
            categoryName: "News",
            number: 1
        )
        try await store.replaceCatalogue(
            playlistId: playlistId,
            categories: [category],
            channels: [channel],
            movies: [],
            series: []
        )

        try await store.setAllowVodDownloads(true, playlistId: playlistId)
        let playlists = try await store.fetchPlaylists()
        XCTAssertEqual(playlists.first?.allowVodDownloads, true)

        let channels = try await store.fetchChannels(playlistId: playlistId, categoryId: nil, query: "world")
        XCTAssertEqual(channels.count, 1)

        let isFav = try await store.toggleFavorite(playlistId: playlistId, contentType: .live, contentId: "ch-1")
        XCTAssertTrue(isFav)

        try await store.deletePlaylist(id: playlistId)
        let remainingPlaylists = try await store.fetchPlaylists()
        let remainingChannels = try await store.fetchChannels(playlistId: playlistId, categoryId: nil, query: nil)
        XCTAssertTrue(remainingPlaylists.isEmpty)
        XCTAssertTrue(remainingChannels.isEmpty)
    }
}
