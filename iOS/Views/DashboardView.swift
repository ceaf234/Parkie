import SwiftUI
import SwiftData
import os.log

/// Main dashboard view showing all parking locations.
struct DashboardView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ParkingLocation.createdAt, order: .reverse) private var locations: [ParkingLocation]

    @State private var showingAddSheet = false
    @State private var selectedLocation: ParkingLocation?
    @State private var editingLocation: ParkingLocation?
    @State private var thumbnails: [UUID: UIImage] = [:]
    @State private var fullImages: [UUID: UIImage] = [:]

    private let logger = Logger(subsystem: "com.parkie.app", category: "Dashboard")
    private let imageStorage = ImageStorageService.shared
    private let syncService = WatchSyncService.shared

    var body: some View {
        NavigationStack {
            Group {
                if locations.isEmpty {
                    emptyStateView
                } else {
                    locationsList
                }
            }
            .navigationTitle("Parkie")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingAddSheet = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddSheet) {
                AddLocationView { name, freeHours, notes, image in
                    await addLocation(name: name, freeHours: freeHours, notes: notes, image: image)
                }
            }
            .sheet(item: $editingLocation) { location in
                AddLocationView(
                    existingLocation: location,
                    existingImage: fullImages[location.id]
                ) { name, freeHours, notes, image in
                    await updateLocation(location, name: name, freeHours: freeHours, notes: notes, image: image)
                }
            }
            .navigationDestination(item: $selectedLocation) { location in
                LocationDetailView(
                    location: location,
                    image: fullImages[location.id],
                    onEdit: {
                        selectedLocation = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            editingLocation = location
                        }
                    },
                    onDelete: {
                        selectedLocation = nil
                        Task {
                            await deleteLocation(location)
                        }
                    }
                )
            }
            .task {
                await loadThumbnails()
                await triggerSync()
            }
            .refreshable {
                await triggerSync()
            }
        }
    }

    // MARK: - Subviews

    private var emptyStateView: some View {
        ContentUnavailableView {
            Label("No Parking Locations", systemImage: "car.fill")
        } description: {
            Text("Add your first parking validation location to get started.")
        } actions: {
            Button {
                showingAddSheet = true
            } label: {
                Text("Add Location")
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private var locationsList: some View {
        List {
            ForEach(locations) { location in
                Button {
                    // Load full image if needed before navigation
                    if fullImages[location.id] == nil {
                        Task {
                            if let image = await imageStorage.loadFullSizeImage(identifier: location.photoLocalIdentifier) {
                                await MainActor.run {
                                    fullImages[location.id] = image
                                }
                            }
                        }
                    }
                    selectedLocation = location
                } label: {
                    LocationRowView(
                        location: location,
                        thumbnail: thumbnails[location.id]
                    )
                }
                .buttonStyle(.plain)
            }
            .onDelete(perform: deleteLocations)
        }
        .listStyle(.plain)
    }

    // MARK: - Data Operations

    private func loadThumbnails() async {
        for location in locations {
            if thumbnails[location.id] == nil {
                if let thumbnail = await imageStorage.loadThumbnail(identifier: location.photoLocalIdentifier) {
                    await MainActor.run {
                        thumbnails[location.id] = thumbnail
                    }
                }
            }

            // Also preload full images
            if fullImages[location.id] == nil {
                if let image = await imageStorage.loadFullSizeImage(identifier: location.photoLocalIdentifier) {
                    await MainActor.run {
                        fullImages[location.id] = image
                    }
                }
            }
        }
    }

    private func addLocation(name: String, freeHours: Double?, notes: String?, image: UIImage?) async -> Bool {
        guard let image = image else {
            logger.error("Cannot add location without image")
            return false
        }

        guard let identifier = await imageStorage.saveImage(image) else {
            logger.error("Failed to save image")
            return false
        }

        let location = ParkingLocation(
            name: name,
            freeHours: freeHours,
            notes: notes,
            photoLocalIdentifier: identifier
        )

        modelContext.insert(location)

        do {
            try modelContext.save()
            logger.info("Added new location: \(name)")

            // Update thumbnails
            if let thumbnail = await imageStorage.loadThumbnail(identifier: identifier) {
                await MainActor.run {
                    thumbnails[location.id] = thumbnail
                    fullImages[location.id] = image
                }
            }

            // Trigger sync to watch
            await triggerSync()

            return true
        } catch {
            logger.error("Failed to save location: \(error.localizedDescription)")
            return false
        }
    }

    private func updateLocation(_ location: ParkingLocation, name: String, freeHours: Double?, notes: String?, image: UIImage?) async -> Bool {
        location.name = name
        location.freeHours = freeHours
        location.notes = notes
        location.updatedAt = Date()

        // If a new image was provided, save it
        if let newImage = image {
            // Delete old image
            await imageStorage.deleteImage(identifier: location.photoLocalIdentifier)

            // Save new image
            if let newIdentifier = await imageStorage.saveImage(newImage) {
                location.photoLocalIdentifier = newIdentifier

                // Update cached images
                if let thumbnail = await imageStorage.loadThumbnail(identifier: newIdentifier) {
                    await MainActor.run {
                        thumbnails[location.id] = thumbnail
                        fullImages[location.id] = newImage
                    }
                }
            }
        }

        do {
            try modelContext.save()
            logger.info("Updated location: \(name)")

            // Trigger sync to watch
            await triggerSync()

            return true
        } catch {
            logger.error("Failed to update location: \(error.localizedDescription)")
            return false
        }
    }

    private func deleteLocations(at offsets: IndexSet) {
        Task {
            for index in offsets {
                let location = locations[index]
                await deleteLocation(location)
            }
        }
    }

    private func deleteLocation(_ location: ParkingLocation) async {
        let identifier = location.photoLocalIdentifier
        let locationId = location.id

        // Delete from context
        modelContext.delete(location)

        do {
            try modelContext.save()
            logger.info("Deleted location")

            // Delete image files
            await imageStorage.deleteImage(identifier: identifier)

            // Remove from caches
            await MainActor.run {
                thumbnails.removeValue(forKey: locationId)
                fullImages.removeValue(forKey: locationId)
            }

            // Trigger sync to watch
            await triggerSync()
        } catch {
            logger.error("Failed to delete location: \(error.localizedDescription)")
        }
    }

    private func triggerSync() async {
        do {
            try await syncService.syncToWatch()
        } catch {
            logger.error("Sync failed: \(error.localizedDescription)")
        }
    }
}

#Preview {
    DashboardView()
        .modelContainer(for: ParkingLocation.self, inMemory: true)
}
