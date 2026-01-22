import Foundation
import UIKit
import os.log

/// Service for storing and retrieving parking location images on iPhone.
actor ImageStorageService {

    static let shared = ImageStorageService()

    private let logger = Logger(subsystem: "com.parkie.app", category: "ImageStorage")

    /// Directory for storing full-size images.
    private let imagesDirectory: URL

    /// Directory for storing watch-optimized images.
    private let watchImagesDirectory: URL

    private init() {
        let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!

        imagesDirectory = documentsDirectory.appendingPathComponent("ParkingImages", isDirectory: true)
        watchImagesDirectory = documentsDirectory.appendingPathComponent("WatchImages", isDirectory: true)

        createDirectoriesIfNeeded()
    }

    private func createDirectoriesIfNeeded() {
        let fileManager = FileManager.default

        if !fileManager.fileExists(atPath: imagesDirectory.path) {
            do {
                try fileManager.createDirectory(at: imagesDirectory, withIntermediateDirectories: true)
                logger.info("Created images directory")
            } catch {
                logger.error("Failed to create images directory: \(error.localizedDescription)")
            }
        }

        if !fileManager.fileExists(atPath: watchImagesDirectory.path) {
            do {
                try fileManager.createDirectory(at: watchImagesDirectory, withIntermediateDirectories: true)
                logger.info("Created watch images directory")
            } catch {
                logger.error("Failed to create watch images directory: \(error.localizedDescription)")
            }
        }
    }

    // MARK: - Save Operations

    /// Saves an image and returns the local identifier (filename).
    /// Creates both full-size and watch-optimized versions.
    func saveImage(_ image: UIImage) async -> String? {
        let identifier = UUID().uuidString + ".jpg"

        // Save full-size image
        guard let fullSizeData = ImageCompressor.compressForStorage(image) else {
            logger.error("Failed to compress image for storage")
            return nil
        }

        let fullSizeURL = imagesDirectory.appendingPathComponent(identifier)

        do {
            try fullSizeData.write(to: fullSizeURL)
            logger.debug("Saved full-size image: \(identifier) (\(ImageCompressor.formatDataSize(fullSizeData)))")
        } catch {
            logger.error("Failed to save full-size image: \(error.localizedDescription)")
            return nil
        }

        // Save watch-optimized image
        if let watchData = ImageCompressor.compressForWatch(image) {
            let watchURL = watchImagesDirectory.appendingPathComponent(identifier)
            do {
                try watchData.write(to: watchURL)
                logger.debug("Saved watch image: \(identifier) (\(ImageCompressor.formatDataSize(watchData)))")
            } catch {
                logger.error("Failed to save watch image: \(error.localizedDescription)")
            }
        }

        return identifier
    }

    // MARK: - Load Operations

    /// Loads the full-size image for display on iPhone.
    func loadFullSizeImage(identifier: String) -> UIImage? {
        let url = imagesDirectory.appendingPathComponent(identifier)

        guard FileManager.default.fileExists(atPath: url.path) else {
            logger.warning("Full-size image not found: \(identifier)")
            return nil
        }

        do {
            let data = try Data(contentsOf: url)
            return UIImage(data: data)
        } catch {
            logger.error("Failed to load full-size image: \(error.localizedDescription)")
            return nil
        }
    }

    /// Loads the watch-optimized image data for sync transfer.
    func loadWatchOptimizedImage(identifier: String) -> Data? {
        let url = watchImagesDirectory.appendingPathComponent(identifier)

        guard FileManager.default.fileExists(atPath: url.path) else {
            // Fall back to full-size image and compress on the fly
            logger.debug("Watch image not found, generating from full-size: \(identifier)")
            if let fullSizeImage = loadFullSizeImage(identifier: identifier) {
                return ImageCompressor.compressForWatch(fullSizeImage)
            }
            return nil
        }

        do {
            let data = try Data(contentsOf: url)
            logger.debug("Loaded watch image: \(identifier) (\(ImageCompressor.formatDataSize(data)))")
            return data
        } catch {
            logger.error("Failed to load watch image: \(error.localizedDescription)")
            return nil
        }
    }

    /// Creates a thumbnail for list display.
    func loadThumbnail(identifier: String, size: CGSize = CGSize(width: 60, height: 60)) -> UIImage? {
        guard let fullImage = loadFullSizeImage(identifier: identifier) else {
            return nil
        }
        return ImageCompressor.createThumbnail(fullImage, size: size)
    }

    // MARK: - Delete Operations

    /// Deletes both full-size and watch-optimized versions of an image.
    func deleteImage(identifier: String) {
        let fileManager = FileManager.default

        let fullSizeURL = imagesDirectory.appendingPathComponent(identifier)
        let watchURL = watchImagesDirectory.appendingPathComponent(identifier)

        do {
            if fileManager.fileExists(atPath: fullSizeURL.path) {
                try fileManager.removeItem(at: fullSizeURL)
                logger.debug("Deleted full-size image: \(identifier)")
            }

            if fileManager.fileExists(atPath: watchURL.path) {
                try fileManager.removeItem(at: watchURL)
                logger.debug("Deleted watch image: \(identifier)")
            }
        } catch {
            logger.error("Failed to delete image: \(error.localizedDescription)")
        }
    }

    /// Deletes all images not referenced by any parking location.
    func cleanupOrphanedImages(validIdentifiers: Set<String>) {
        let fileManager = FileManager.default

        for directory in [imagesDirectory, watchImagesDirectory] {
            do {
                let files = try fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
                for fileURL in files {
                    let identifier = fileURL.lastPathComponent
                    if !validIdentifiers.contains(identifier) {
                        try fileManager.removeItem(at: fileURL)
                        logger.debug("Cleaned up orphaned image: \(identifier)")
                    }
                }
            } catch {
                logger.error("Failed to cleanup orphaned images: \(error.localizedDescription)")
            }
        }
    }

    // MARK: - Utility

    /// Returns the total size of stored images.
    func calculateStorageUsage() -> (fullSize: Int64, watch: Int64) {
        let fileManager = FileManager.default
        var fullSizeTotal: Int64 = 0
        var watchTotal: Int64 = 0

        for (directory, total) in [(imagesDirectory, \Int64.self), (watchImagesDirectory, \Int64.self)] {
            do {
                let files = try fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.fileSizeKey])
                for fileURL in files {
                    let attributes = try fileManager.attributesOfItem(atPath: fileURL.path)
                    let size = (attributes[.size] as? Int64) ?? 0
                    if directory == imagesDirectory {
                        fullSizeTotal += size
                    } else {
                        watchTotal += size
                    }
                }
            } catch {
                logger.error("Failed to calculate storage: \(error.localizedDescription)")
            }
        }

        return (fullSizeTotal, watchTotal)
    }
}
