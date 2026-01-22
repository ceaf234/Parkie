import SwiftUI
import SwiftData

@main
struct ParkieApp: App {
    let modelContainer: ModelContainer

    init() {
        do {
            let schema = Schema([ParkingLocation.self])
            let modelConfiguration = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: false
            )
            modelContainer = try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not initialize ModelContainer: \(error)")
        }

        // Initialize sync service to set up WatchConnectivity
        _ = WatchSyncService.shared
    }

    var body: some Scene {
        WindowGroup {
            DashboardView()
        }
        .modelContainer(modelContainer)
    }
}
