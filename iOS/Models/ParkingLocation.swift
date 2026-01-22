import Foundation
import SwiftData

/// SwiftData model for parking validation locations stored on iPhone.
@Model
final class ParkingLocation {
    /// Unique identifier for the location.
    @Attribute(.unique) var id: UUID

    /// Name of the parking location (required, non-empty).
    var name: String

    /// Number of free hours available (optional).
    var freeHours: Double?

    /// Additional notes about the location (optional).
    var notes: String?

    /// Filename/path to the stored image in app documents.
    var photoLocalIdentifier: String

    /// When the location was first created.
    var createdAt: Date

    /// When the location was last updated.
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        freeHours: Double? = nil,
        notes: String? = nil,
        photoLocalIdentifier: String,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.freeHours = freeHours
        self.notes = notes
        self.photoLocalIdentifier = photoLocalIdentifier
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    /// Converts the SwiftData model to a DTO for sync.
    /// Note: photoData must be populated separately by reading from storage.
    func toDTO(photoData: Data? = nil) -> ParkingLocationDTO {
        ParkingLocationDTO(
            id: id,
            name: name,
            freeHours: freeHours,
            notes: notes,
            updatedAt: updatedAt,
            createdAt: createdAt,
            photoData: photoData
        )
    }

    /// Updates this model from a DTO (used during edit).
    func update(from dto: ParkingLocationDTO) {
        name = dto.name
        freeHours = dto.freeHours
        notes = dto.notes
        updatedAt = Date()
    }
}

extension ParkingLocation {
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
