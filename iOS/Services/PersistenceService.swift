import Foundation
import SwiftData
import os.log

/// Service for managing parking location persistence using SwiftData.
@MainActor
final class PersistenceService {

    static let shared = PersistenceService()

    let container: ModelContainer
    let context: ModelContext

    private let logger = Logger(subsystem: "com.parkie.app", category: "Persistence")

    private init() {
        do {
            let schema = Schema([ParkingLocation.self])
            let modelConfiguration = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: false
            )
            container = try ModelContainer(for: schema, configurations: [modelConfiguration])
            context = ModelContext(container)
            logger.info("SwiftData container initialized successfully")
        } catch {
            fatalError("Failed to initialize SwiftData container: \(error)")
        }
    }

    // MARK: - CRUD Operations

    /// Fetches all parking locations, sorted by creation date (newest first).
    func fetchAllLocations() throws -> [ParkingLocation] {
        let descriptor = FetchDescriptor<ParkingLocation>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        let locations = try context.fetch(descriptor)
        logger.debug("Fetched \(locations.count) parking locations")
        return locations
    }

    /// Fetches a single parking location by ID.
    func fetchLocation(byId id: UUID) throws -> ParkingLocation? {
        let descriptor = FetchDescriptor<ParkingLocation>(
            predicate: #Predicate { $0.id == id }
        )
        return try context.fetch(descriptor).first
    }

    /// Saves a new parking location.
    func saveLocation(_ location: ParkingLocation) throws {
        context.insert(location)
        try context.save()
        logger.info("Saved new parking location: \(location.name)")
    }

    /// Updates an existing parking location.
    func updateLocation(_ location: ParkingLocation) throws {
        location.updatedAt = Date()
        try context.save()
        logger.info("Updated parking location: \(location.name)")
    }

    /// Deletes a parking location.
    func deleteLocation(_ location: ParkingLocation) throws {
        let locationName = location.name
        context.delete(location)
        try context.save()
        logger.info("Deleted parking location: \(locationName)")
    }

    /// Deletes a parking location by ID.
    func deleteLocation(byId id: UUID) throws {
        if let location = try fetchLocation(byId: id) {
            try deleteLocation(location)
        }
    }

    // MARK: - Sync Support

    /// Returns all current location IDs for sync comparison.
    func fetchAllLocationIds() throws -> Set<UUID> {
        let locations = try fetchAllLocations()
        return Set(locations.map { $0.id })
    }

    /// Creates DTOs for all locations with their photo data for sync.
    func createDTOsForSync(imageStorage: ImageStorageService) async throws -> [ParkingLocationDTO] {
        let locations = try fetchAllLocations()
        var dtos: [ParkingLocationDTO] = []

        for location in locations {
            let photoData = await imageStorage.loadWatchOptimizedImage(identifier: location.photoLocalIdentifier)
            let dto = location.toDTO(photoData: photoData)
            dtos.append(dto)
        }

        logger.debug("Created \(dtos.count) DTOs for sync")
        return dtos
    }
}
