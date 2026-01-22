import SwiftUI

/// Main list view showing all parking locations on Apple Watch.
struct LocationListView: View {
    @ObservedObject var syncManager: WatchSyncManager
    @Binding var selectedLocationId: UUID?
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            Group {
                if syncManager.locations.isEmpty {
                    emptyStateView
                } else {
                    locationsList
                }
            }
            .navigationTitle("Parkie")
            .navigationDestination(for: UUID.self) { locationId in
                if let location = syncManager.locations.first(where: { $0.id == locationId }) {
                    WatchDetailView(location: location)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if syncManager.isSyncing {
                        ProgressView()
                    } else {
                        Button {
                            syncManager.requestSync()
                        } label: {
                            Image(systemName: "arrow.triangle.2.circlepath")
                        }
                        .disabled(!syncManager.isPhoneReachable)
                    }
                }
            }
            .onChange(of: scenePhase) { oldPhase, newPhase in
                if newPhase == .active {
                    // Clear selection when app becomes active
                    selectedLocationId = nil

                    // Request sync when app becomes active
                    syncManager.requestSync()
                }
            }
        }
    }

    // MARK: - Subviews

    private var emptyStateView: some View {
        VStack(spacing: 12) {
            Image(systemName: "car.fill")
                .font(.largeTitle)
                .foregroundStyle(.secondary)

            Text("No Locations")
                .font(.headline)

            Text("Add parking locations on your iPhone")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            if let lastSync = syncManager.lastSyncDate {
                Text(DateFormatting.lastSyncedString(from: lastSync))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .padding(.top, 8)
            }

            if !syncManager.isPhoneReachable {
                Label("iPhone not connected", systemImage: "iphone.slash")
                    .font(.caption2)
                    .foregroundStyle(.orange)
                    .padding(.top, 4)
            }
        }
        .padding()
    }

    private var locationsList: some View {
        List {
            ForEach(syncManager.locations) { location in
                NavigationLink(value: location.id) {
                    LocationRow(location: location)
                }
            }

            // Sync status footer
            Section {
                VStack(alignment: .center, spacing: 4) {
                    if let lastSync = syncManager.lastSyncDate {
                        Text(DateFormatting.lastSyncedString(from: lastSync))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    if !syncManager.isPhoneReachable {
                        Label("iPhone not connected", systemImage: "iphone.slash")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }
        }
        .listStyle(.carousel)
    }
}

/// Row view for a single location in the list.
struct LocationRow: View {
    let location: ParkingLocationDTO

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(location.name)
                .font(.headline)
                .lineLimit(2)

            if let freeHoursDisplay = location.freeHoursDisplay {
                Text(freeHoursDisplay)
                    .font(.caption)
                    .foregroundStyle(.blue)
            }

            if let notes = location.notes, !notes.isEmpty {
                Text(notes)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 4)
    }
}

#Preview("With Locations") {
    LocationListView(
        syncManager: WatchSyncManager.shared,
        selectedLocationId: .constant(nil)
    )
}

#Preview("Empty") {
    LocationListView(
        syncManager: WatchSyncManager.shared,
        selectedLocationId: .constant(nil)
    )
}
