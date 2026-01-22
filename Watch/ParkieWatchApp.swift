import SwiftUI
import WatchKit
import os.log

@main
struct ParkieWatchApp: App {
    @StateObject private var syncManager = WatchSyncManager.shared
    @State private var selectedLocationId: UUID?
    @Environment(\.scenePhase) private var scenePhase

    private let logger = Logger(subsystem: "com.parkie.app.watchkitapp", category: "App")

    var body: some Scene {
        WindowGroup {
            LocationListView(
                syncManager: syncManager,
                selectedLocationId: $selectedLocationId
            )
            .onChange(of: scenePhase) { oldPhase, newPhase in
                handleScenePhaseChange(from: oldPhase, to: newPhase)
            }
            .onAppear {
                // Schedule initial background refresh
                syncManager.scheduleBackgroundRefresh()
            }
        }
        .backgroundTask(.appRefresh("com.parkie.app.watchkitapp.refresh")) {
            await handleBackgroundRefresh()
        }
    }

    private func handleScenePhaseChange(from oldPhase: ScenePhase, to newPhase: ScenePhase) {
        switch newPhase {
        case .active:
            logger.info("App became active")

            // Clear detail view selection when returning to app
            selectedLocationId = nil

            // Request sync when app becomes active
            syncManager.requestSync()

            // Reload from cache in case we received background updates
            Task {
                await syncManager.reloadFromCache()
            }

        case .inactive:
            logger.info("App became inactive")

        case .background:
            logger.info("App entered background")

            // Schedule next background refresh
            syncManager.scheduleBackgroundRefresh()

        @unknown default:
            break
        }
    }

    private func handleBackgroundRefresh() async {
        logger.info("Background refresh triggered")

        // Request sync if phone is reachable
        await MainActor.run {
            syncManager.requestSync()
        }

        // Schedule next refresh
        await MainActor.run {
            syncManager.scheduleBackgroundRefresh()
        }
    }
}
