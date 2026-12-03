import Foundation

/// Safe, non-copyrighted placeholder data for Milestone A navigation shell and Xcode Previews.
public enum MockCatalogue {
    public static let samplePlaylistId = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!

    public static let samplePlaylist = Playlist(
        id: samplePlaylistId,
        displayName: "Demo Sample Playlist",
        sourceType: .m3uURL,
        credentialRef: PlaylistCredentialReference(key: "demo-playlist-key"),
        allowVodDownloads: false,
        status: .connected,
        lastRefreshAt: Date()
    )

    public static let channels: [Channel] = [
        Channel(
            id: "ch-1",
            playlistId: samplePlaylistId,
            providerId: "101",
            name: "Global News Live",
            streamURL: URL(string: "https://example.com/stream/news.m3u8")!,
            categoryId: "news",
            categoryName: "News",
            tvgId: "news.global",
            number: 101
        ),
        Channel(
            id: "ch-2",
            playlistId: samplePlaylistId,
            providerId: "102",
            name: "Earth & Science",
            streamURL: URL(string: "https://example.com/stream/science.m3u8")!,
            categoryId: "doc",
            categoryName: "Documentary",
            tvgId: "science.earth",
            number: 102
        ),
        Channel(
            id: "ch-3",
            playlistId: samplePlaylistId,
            providerId: "103",
            name: "Classic Cinema Stream",
            streamURL: URL(string: "https://example.com/stream/cinema.m3u8")!,
            categoryId: "movies",
            categoryName: "Entertainment",
            tvgId: "cinema.classic",
            number: 103
        )
    ]

    public static let movies: [Movie] = [
        Movie(
            id: "mov-1",
            playlistId: samplePlaylistId,
            providerId: "201",
            name: "Northern Lights",
            streamURL: URL(string: "https://example.com/vod/northern.mp4")!,
            categoryId: "doc-vod",
            categoryName: "Documentary",
            plot: "An expedition across the Arctic circle.",
            year: "2025",
            genre: "Documentary",
            durationSeconds: 5400
        ),
        Movie(
            id: "mov-2",
            playlistId: samplePlaylistId,
            providerId: "202",
            name: "Orbital Horizon",
            streamURL: URL(string: "https://example.com/vod/orbital.mp4")!,
            categoryId: "scifi-vod",
            categoryName: "Sci-Fi",
            plot: "A deep-space relay crew intercepts a distant signal.",
            year: "2024",
            genre: "Sci-Fi",
            durationSeconds: 6840
        )
    ]

    public static let series: [Series] = [
        Series(
            id: "ser-1",
            playlistId: samplePlaylistId,
            providerId: "301",
            name: "Ocean Depths",
            categoryId: "nature-ser",
            categoryName: "Nature",
            plot: "Exploring unexplored deep-sea trenches.",
            year: "2025",
            genre: "Documentary"
        )
    ]
}
