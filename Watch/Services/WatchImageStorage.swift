import Foundation
import WatchKit
import os.log

/// Service for storing and retrieving images on Apple Watch.
actor WatchImageStorage {

    static let shared = WatchImageStorage()

    private let logger = Logger(subsystem: "com.parkie.app.watchkitapp", category: "ImageStorage")

    /// Directory for storing cached images.
    private let imagesDirectory: URL

    private init() {
        let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        imagesDirectory = documentsDirectory.appendingPathComponent("CachedImages", isDirectory: true)
        createDirectoryIfNeeded()
    }

    private func createDirectoryIfNeeded() {
        let fileManager = FileManager.default
        if !fileManager.fileExists(atPath: imagesDirectory.path) {
            do {
                try fileManager.createDirectory(at: imagesDirectory, withIntermediateDirectories: true)
                logger.info("Created images directory")
            } catch {
                logger.error("Failed to create images directory: \(error.localizedDescription)")
            }
        }
    }

    // MARK: - Save Operations

    /// Saves image data for a location.
    func saveImage(data: Data, forId id: UUID) {
        let filename = "\(id.uuidString).jpg"
        let url = imagesDirectory.appendingPathComponent(filename)

        do {
            try data.write(to: url)
            logger.debug("Saved image for \(id.uuidString) (\(ImageCompressor.formatDataSize(data)))")
        } catch {
            logger.error("Failed to save image: \(error.localizedDescription)")
        }
    }

    // MARK: - Load Operations

    /// Loads image data for a location.
    func loadImageData(forId id: UUID) -> Data? {
        let filename = "\(id.uuidString).jpg"
        let url = imagesDirectory.appendingPathComponent(filename)

        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }

        do {
            return try Data(contentsOf: url)
        } catch {
            logger.error("Failed to load image: \(error.localizedDescription)")
            return nil
        }
    }

    /// Loads image as UIImage for a location.
    func loadImage(forId id: UUID) -> UIImage? {
        guard let data = loadImageData(forId: id) else {
            return nil
        }
        return UIImage(data: data)
    }

    // MARK: - Delete Operations

    /// Deletes image for a location.
    func deleteImage(forId id: UUID) {
        let filename = "\(id.uuidString).jpg"
        let url = imagesDirectory.appendingPathComponent(filename)

        guard FileManager.default.fileExists(atPath: url.path) else {
            return
        }

        do {
            try FileManager.default.removeItem(at: url)
            logger.debug("Deleted image for \(id.uuidString)")
        } catch {
            logger.error("Failed to delete image: \(error.localizedDescription)")
        }
    }

    /// Deletes all images not in the provided set of IDs.
    func deleteOrphanedImages(keepingIds validIds: Set<UUID>) {
        let fileManager = FileManager.default

        do {
            let files = try fileManager.contentsOfDirectory(at: imagesDirectory, includingPropertiesForKeys: nil)

            for fileURL in files {
                let filename = fileURL.deletingPathExtension().lastPathComponent
                if let id = UUID(uuidString: filename), !validIds.contains(id) {
                    try fileManager.removeItem(at: fileURL)
                    logger.debug("Deleted orphaned image: \(filename)")
                }
            }
        } catch {
            logger.error("Failed to cleanup orphaned images: \(error.localizedDescription)")
        }
    }

    /// Clears all cached images.
    func clearAll() {
        let fileManager = FileManager.default

        do {
            let files = try fileManager.contentsOfDirectory(at: imagesDirectory, includingPropertiesForKeys: nil)
            for fileURL in files {
                try fileManager.removeItem(at: fileURL)
            }
            logger.info("Cleared all cached images")
        } catch {
            logger.error("Failed to clear images: \(error.localizedDescription)")
        }
    }
}
