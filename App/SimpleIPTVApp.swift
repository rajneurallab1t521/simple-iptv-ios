import SwiftUI
import IPTVFeatures

@main
struct SimpleIPTVApp: App {
    @State private var dependencies = AppDependencies()

    var body: some Scene {
        WindowGroup {
            AppShellView(viewModel: dependencies.coordinatorViewModel)
        }
    }
}
