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

        prefs.seekIncrementSeconds = 999
        prefs.epgRefreshIntervalHours = 0
        await store.save(prefs)

        let reloaded = await store.load()
        XCTAssertEqual(reloaded.seekIncrementSeconds, 10)
        XCTAssertEqual(reloaded.epgRefreshIntervalHours, 1)
    }

    func testSwiftDataCatalogueStore_SaveQueryAndCascadeDelete() async throws {
        let container = try SwiftDataCatalogueStore.makeContainer(inMemory: true)
        let store = SwiftDataCatalogueStore(modelContainer: container)

        let playlistId = UUID()
        let playlist = Playlist(
            id: playlistId,
            displayName: "Test M3U",
            sourceType: .m3uURL,
            credentialRef: PlaylistCredentialReference(key: "cred-\(playlistId.uuidString)")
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

    func testSwiftDataCatalogueStore_SortsMediaByDateOrder() async throws {
        let container = try SwiftDataCatalogueStore.makeContainer(inMemory: true)
        let store = SwiftDataCatalogueStore(modelContainer: container)
        let playlistId = UUID()
        let playlist = Playlist(
            id: playlistId,
            displayName: "VOD Test",
            sourceType: .xtream,
            credentialRef: PlaylistCredentialReference(key: "cred-\(playlistId.uuidString)")
        )
        try await store.savePlaylist(playlist)

        let older = Date(timeIntervalSince1970: 1_700_000_000)
        let newer = Date(timeIntervalSince1970: 1_710_000_000)

        let movies = [
            Movie(
                id: "m-alpha",
                playlistId: playlistId,
                providerId: "1",
                name: "Alpha Movie",
                streamURL: URL(string: "https://example.com/a.mp4")!,
                categoryId: "cat-m",
                categoryName: "Movies",
                addedAt: older,
                sortOrder: 0
            ),
            Movie(
                id: "m-zeta",
                playlistId: playlistId,
                providerId: "2",
                name: "Zeta Movie",
                streamURL: URL(string: "https://example.com/z.mp4")!,
                categoryId: "cat-m",
                categoryName: "Movies",
                addedAt: newer,
                sortOrder: 1
            )
        ]

        let series = [
            Series(
                id: "s-alpha",
                playlistId: playlistId,
                providerId: "1",
                name: "Alpha Series",
                categoryId: "cat-s",
                categoryName: "Series",
                addedAt: older,
                sortOrder: 0
            ),
            Series(
                id: "s-zeta",
                playlistId: playlistId,
                providerId: "2",
                name: "Zeta Series",
                categoryId: "cat-s",
                categoryName: "Series",
                addedAt: newer,
                sortOrder: 1
            )
        ]

        try await store.replaceCatalogue(
            playlistId: playlistId,
            categories: [],
            channels: [],
            movies: movies,
            series: series
        )

        let fetchedMovies = try await store.fetchMovies(playlistId: playlistId, categoryId: nil, query: nil)
        XCTAssertEqual(fetchedMovies.map(\.name), ["Zeta Movie", "Alpha Movie"])

        let fetchedSeries = try await store.fetchSeries(playlistId: playlistId, categoryId: nil, query: nil)
        XCTAssertEqual(fetchedSeries.map(\.name), ["Zeta Series", "Alpha Series"])
    }
}
