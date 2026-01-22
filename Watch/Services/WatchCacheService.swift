import Foundation
import os.log

/// Service for caching parking location data on Apple Watch.
actor WatchCacheService {

    static let shared = WatchCacheService()

    private let logger = Logger(subsystem: "com.parkie.app.watchkitapp", category: "Cache")

    private let cacheFileURL: URL
    private let lastSyncFileURL: URL

    private var cachedLocations: [ParkingLocationDTO] = []

    private init() {
        let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        cacheFileURL = documentsDirectory.appendingPathComponent("locations_cache.json")
        lastSyncFileURL = documentsDirectory.appendingPathComponent("last_sync.txt")

        Task {
            await loadFromDisk()
        }
    }

    // MARK: - Public API

    /// Returns all cached locations.
    func getAllLocations() -> [ParkingLocationDTO] {
        return cachedLocations
    }

    /// Returns a specific location by ID.
    func getLocation(byId id: UUID) -> ParkingLocationDTO? {
        return cachedLocations.first { $0.id == id }
    }

    /// Updates the cache with new locations from sync.
    /// This replaces the entire cache with the new data.
    func updateCache(with locations: [ParkingLocationDTO]) async {
        logger.info("Updating cache with \(locations.count) locations")

        // Store locations without photo data in cache file
        let locationsWithoutPhotos = locations.map { $0.withoutPhotoData() }
        cachedLocations = locationsWithoutPhotos

        // Save images separately
        let imageStorage = WatchImageStorage.shared
        for location in locations {
            if let photoData = location.photoData {
                await imageStorage.saveImage(data: photoData, forId: location.id)
            }
        }

        // Clean up orphaned images
        let validIds = Set(locations.map { $0.id })
        await imageStorage.deleteOrphanedImages(keepingIds: validIds)

        // Persist to disk
        await saveToDisk()
        await saveLastSyncDate()

        logger.info("Cache updated successfully")
    }

    /// Returns the last sync date.
    func getLastSyncDate() -> Date? {
        guard FileManager.default.fileExists(atPath: lastSyncFileURL.path) else {
            return nil
        }

        do {
            let dateString = try String(contentsOf: lastSyncFileURL, encoding: .utf8)
            let formatter = ISO8601DateFormatter()
            return formatter.date(from: dateString)
        } catch {
            logger.error("Failed to read last sync date: \(error.localizedDescription)")
            return nil
        }
    }

    /// Clears all cached data.
    func clearCache() async {
        cachedLocations = []

        let fileManager = FileManager.default

        if fileManager.fileExists(atPath: cacheFileURL.path) {
            try? fileManager.removeItem(at: cacheFileURL)
        }

        if fileManager.fileExists(atPath: lastSyncFileURL.path) {
            try? fileManager.removeItem(at: lastSyncFileURL)
        }

        await WatchImageStorage.shared.clearAll()

        logger.info("Cache cleared")
    }

    // MARK: - Persistence

    private func loadFromDisk() {
        guard FileManager.default.fileExists(atPath: cacheFileURL.path) else {
            logger.info("No cache file found")
            return
        }

        do {
            let data = try Data(contentsOf: cacheFileURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            self.cachedLocations = try decoder.decode([ParkingLocationDTO].self, from: data)
            logger.info("Loaded \(self.cachedLocations.count) locations from cache")
        } catch {
            logger.error("Failed to load cache: \(error.localizedDescription)")
        }
    }

    private func saveToDisk() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(self.cachedLocations)
            try data.write(to: cacheFileURL)
            logger.debug("Saved \(self.cachedLocations.count) locations to cache")
        } catch {
            logger.error("Failed to save cache: \(error.localizedDescription)")
        }
    }

    private func saveLastSyncDate() {
        let formatter = ISO8601DateFormatter()
        let dateString = formatter.string(from: Date())

        do {
            try dateString.write(to: lastSyncFileURL, atomically: true, encoding: .utf8)
        } catch {
            logger.error("Failed to save last sync date: \(error.localizedDescription)")
        }
    }
}
