import Foundation
import SwiftData
import IPTVCore
import IPTVData
import IPTVDomain
import IPTVFeatures
import IPTVPlayback

@MainActor
final class AppDependencies {
    let coordinatorViewModel: AppCoordinatorViewModel

    init() {
        let container: SwiftData.ModelContainer
        do {
            container = try SwiftDataCatalogueStore.makeContainer(inMemory: false)
        } catch {
            // Fallback to in-memory if persistent store initialization fails
            container = try! SwiftDataCatalogueStore.makeContainer(inMemory: true)
        }

        let store = SwiftDataCatalogueStore(modelContainer: container)
        let credentialStore = KeychainCredentialStore()
        let preferencesStore = UserDefaultsPreferencesStore()
        let httpClient = SafeHTTPClient()

        let m3uImporter = M3uPlaylistImporter(
            httpClient: httpClient,
            credentialStore: credentialStore,
            playlistRepository: store,
            catalogueRepository: store
        )

        let xtreamClient = XtreamAPIClient(httpClient: httpClient)
        let xtreamImporter = XtreamPlaylistImporter(
            apiClient: xtreamClient,
            credentialStore: credentialStore,
            playlistRepository: store,
            catalogueRepository: store
        )

        let epgSync = EPGSyncService(httpClient: httpClient, epgRepository: store)
        let downloadCoordinator = VodDownloadCoordinator(
            downloadRepository: store,
            preferencesStore: preferencesStore
        )
        let playerEngine = AVPlayerEngine()

        self.coordinatorViewModel = AppCoordinatorViewModel(
            playlistRepository: store,
            catalogueRepository: store,
            userActivityRepository: store,
            epgRepository: store,
            downloadRepository: store,
            credentialStore: credentialStore,
            preferencesStore: preferencesStore,
            m3uImporter: m3uImporter,
            xtreamImporter: xtreamImporter,
            epgSyncService: epgSync,
            downloadCoordinator: downloadCoordinator,
            playerEngine: playerEngine
        )
    }
}
