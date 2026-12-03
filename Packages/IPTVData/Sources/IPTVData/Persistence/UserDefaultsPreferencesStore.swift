import Foundation
import IPTVDomain

/// Stores non-secret app preferences in UserDefaults. Never use for credentials or tokenized URLs.
public actor UserDefaultsPreferencesStore: PreferencesStore {
    private enum Keys {
        static let defaultPlaylistId = "simpleiptv.defaultPlaylistId"
        static let seekIncrementSeconds = "simpleiptv.seekIncrementSeconds"
        static let wifiOnlyDownloads = "simpleiptv.wifiOnlyDownloads"
        static let autoplayNextEpisode = "simpleiptv.autoplayNextEpisode"
        static let epgRefreshIntervalHours = "simpleiptv.epgRefreshIntervalHours"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() async -> AppPreferences {
        let playlistUUID = defaults.string(forKey: Keys.defaultPlaylistId).flatMap(UUID.init(uuidString:))
        let rawSeek = defaults.object(forKey: Keys.seekIncrementSeconds) as? Int ?? 10
        let seekIncrement = [10, 30, 60].contains(rawSeek) ? rawSeek : 10
        let wifiOnly = defaults.object(forKey: Keys.wifiOnlyDownloads) as? Bool ?? true
        let autoplay = defaults.object(forKey: Keys.autoplayNextEpisode) as? Bool ?? true
        let rawEPGHours = defaults.object(forKey: Keys.epgRefreshIntervalHours) as? Int ?? 24
        let epgHours = max(1, min(rawEPGHours, 168))

        return AppPreferences(
            defaultPlaylistId: playlistUUID,
            seekIncrementSeconds: seekIncrement,
            wifiOnlyDownloads: wifiOnly,
            autoplayNextEpisode: autoplay,
            epgRefreshIntervalHours: epgHours
        )
    }

    public func save(_ preferences: AppPreferences) async {
        if let id = preferences.defaultPlaylistId {
            defaults.set(id.uuidString, forKey: Keys.defaultPlaylistId)
        } else {
            defaults.removeObject(forKey: Keys.defaultPlaylistId)
        }
        let clampedSeek = [10, 30, 60].contains(preferences.seekIncrementSeconds) ? preferences.seekIncrementSeconds : 10
        defaults.set(clampedSeek, forKey: Keys.seekIncrementSeconds)
        defaults.set(preferences.wifiOnlyDownloads, forKey: Keys.wifiOnlyDownloads)
        defaults.set(preferences.autoplayNextEpisode, forKey: Keys.autoplayNextEpisode)
        defaults.set(max(1, min(preferences.epgRefreshIntervalHours, 168)), forKey: Keys.epgRefreshIntervalHours)
    }
}
