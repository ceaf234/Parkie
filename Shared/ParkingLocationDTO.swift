import Foundation

/// Data Transfer Object for syncing parking locations between iPhone and Watch.
/// This is the canonical representation used for WatchConnectivity transfers.
struct ParkingLocationDTO: Codable, Identifiable, Equatable {
    let id: UUID
    let name: String
    let freeHours: Double?
    let notes: String?
    let updatedAt: Date
    let createdAt: Date

    /// JPEG image data for the parking location photo.
    /// Compressed and resized for efficient transfer to Watch.
    var photoData: Data?

    init(
        id: UUID,
        name: String,
        freeHours: Double?,
        notes: String?,
        updatedAt: Date,
        createdAt: Date,
        photoData: Data? = nil
    ) {
        self.id = id
        self.name = name
        self.freeHours = freeHours
        self.notes = notes
        self.updatedAt = updatedAt
        self.createdAt = createdAt
        self.photoData = photoData
    }

    /// Returns a copy without photo data, useful for lightweight operations.
    func withoutPhotoData() -> ParkingLocationDTO {
        ParkingLocationDTO(
            id: id,
            name: name,
            freeHours: freeHours,
            notes: notes,
            updatedAt: updatedAt,
            createdAt: createdAt,
            photoData: nil
        )
    }
}

extension ParkingLocationDTO {
    /// Formatted free hours display string.
    var freeHoursDisplay: String? {
        guard let hours = freeHours else { return nil }
        if hours == 1 {
            return "1 hour free"
        } else if hours == floor(hours) {
            return "\(Int(hours)) hours free"
        } else {
            return String(format: "%.1f hours free", hours)
        }
    }
}
