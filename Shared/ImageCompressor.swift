import Foundation

#if os(iOS)
import UIKit
public typealias PlatformImage = UIImage
#elseif os(watchOS)
import WatchKit
public typealias PlatformImage = UIImage
#endif

/// Utility for compressing and resizing images for efficient storage and transfer.
enum ImageCompressor {

    /// Maximum width for Watch-optimized images.
    static let watchMaxWidth: CGFloat = 600

    /// Maximum width for full-size stored images on iPhone.
    static let fullSizeMaxWidth: CGFloat = 1200

    /// JPEG compression quality for Watch transfers (0.0 to 1.0).
    static let watchCompressionQuality: CGFloat = 0.6

    /// JPEG compression quality for iPhone storage.
    static let storageCompressionQuality: CGFloat = 0.8

    /// Compresses an image for Watch transfer.
    /// - Parameters:
    ///   - image: The source image.
    ///   - maxWidth: Maximum width (defaults to watchMaxWidth).
    ///   - quality: JPEG quality (defaults to watchCompressionQuality).
    /// - Returns: Compressed JPEG data, or nil if compression fails.
    static func compressForWatch(
        _ image: PlatformImage,
        maxWidth: CGFloat = watchMaxWidth,
        quality: CGFloat = watchCompressionQuality
    ) -> Data? {
        let resized = resizeImage(image, maxWidth: maxWidth)
        return resized.jpegData(compressionQuality: quality)
    }

    /// Compresses an image for iPhone storage.
    /// - Parameters:
    ///   - image: The source image.
    ///   - maxWidth: Maximum width (defaults to fullSizeMaxWidth).
    ///   - quality: JPEG quality (defaults to storageCompressionQuality).
    /// - Returns: Compressed JPEG data, or nil if compression fails.
    static func compressForStorage(
        _ image: PlatformImage,
        maxWidth: CGFloat = fullSizeMaxWidth,
        quality: CGFloat = storageCompressionQuality
    ) -> Data? {
        let resized = resizeImage(image, maxWidth: maxWidth)
        return resized.jpegData(compressionQuality: quality)
    }

    /// Resizes an image to fit within the specified maximum width while maintaining aspect ratio.
    /// - Parameters:
    ///   - image: The source image.
    ///   - maxWidth: The maximum width for the resized image.
    /// - Returns: The resized image, or the original if it's already smaller.
    static func resizeImage(_ image: PlatformImage, maxWidth: CGFloat) -> PlatformImage {
        let originalSize = image.size

        guard originalSize.width > maxWidth else {
            return image
        }

        let scaleFactor = maxWidth / originalSize.width
        let newSize = CGSize(
            width: originalSize.width * scaleFactor,
            height: originalSize.height * scaleFactor
        )

        #if os(iOS)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
        #elseif os(watchOS)
        UIGraphicsBeginImageContextWithOptions(newSize, false, image.scale)
        defer { UIGraphicsEndImageContext() }
        image.draw(in: CGRect(origin: .zero, size: newSize))
        return UIGraphicsGetImageFromCurrentImageContext() ?? image
        #endif
    }

    /// Creates a thumbnail from an image.
    /// - Parameters:
    ///   - image: The source image.
    ///   - size: The target thumbnail size.
    /// - Returns: A thumbnail image.
    static func createThumbnail(_ image: PlatformImage, size: CGSize = CGSize(width: 80, height: 80)) -> PlatformImage {
        let aspectWidth = size.width / image.size.width
        let aspectHeight = size.height / image.size.height
        let aspectRatio = max(aspectWidth, aspectHeight)

        let scaledSize = CGSize(
            width: image.size.width * aspectRatio,
            height: image.size.height * aspectRatio
        )

        #if os(iOS)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            let origin = CGPoint(
                x: (size.width - scaledSize.width) / 2,
                y: (size.height - scaledSize.height) / 2
            )
            image.draw(in: CGRect(origin: origin, size: scaledSize))
        }
        #elseif os(watchOS)
        UIGraphicsBeginImageContextWithOptions(size, false, image.scale)
        defer { UIGraphicsEndImageContext() }
        let origin = CGPoint(
            x: (size.width - scaledSize.width) / 2,
            y: (size.height - scaledSize.height) / 2
        )
        image.draw(in: CGRect(origin: origin, size: scaledSize))
        return UIGraphicsGetImageFromCurrentImageContext() ?? image
        #endif
    }

    /// Estimates the size of image data in a human-readable format.
    static func formatDataSize(_ data: Data) -> String {
        let bytes = data.count
        if bytes < 1024 {
            return "\(bytes) B"
        } else if bytes < 1024 * 1024 {
            return String(format: "%.1f KB", Double(bytes) / 1024)
        } else {
            return String(format: "%.1f MB", Double(bytes) / (1024 * 1024))
        }
    }
}
