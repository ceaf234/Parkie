import Foundation

/// Message types for WatchConnectivity communication between iPhone and Watch.
enum SyncMessageType: String, Codable {
    case requestSync = "requestSync"
    case syncPayload = "syncPayload"
    case syncComplete = "syncComplete"
    case error = "error"
}

/// Container for sync messages sent via WatchConnectivity.
struct SyncMessage: Codable {
    let type: SyncMessageType
    let timestamp: Date

    /// For syncPayload: encoded array of ParkingLocationDTO
    var payload: Data?

    /// For error messages
    var errorMessage: String?

    init(type: SyncMessageType, payload: Data? = nil, errorMessage: String? = nil) {
        self.type = type
        self.timestamp = Date()
        self.payload = payload
        self.errorMessage = errorMessage
    }

    /// Creates a request sync message from Watch to iPhone.
    static func requestSync() -> SyncMessage {
        SyncMessage(type: .requestSync)
    }

    /// Creates a sync payload message from iPhone to Watch.
    static func syncPayload(locations: [ParkingLocationDTO]) throws -> SyncMessage {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(locations)
        return SyncMessage(type: .syncPayload, payload: data)
    }

    /// Decodes the payload as an array of ParkingLocationDTO.
    func decodeLocations() throws -> [ParkingLocationDTO] {
        guard let data = payload else {
            return []
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode([ParkingLocationDTO].self, from: data)
    }

    /// Creates a sync complete acknowledgment.
    static func syncComplete() -> SyncMessage {
        SyncMessage(type: .syncComplete)
    }

    /// Creates an error message.
    static func error(_ message: String) -> SyncMessage {
        SyncMessage(type: .error, errorMessage: message)
    }
}

extension SyncMessage {
    /// Encodes the message to a dictionary for WatchConnectivity transfer.
    func toDictionary() throws -> [String: Any] {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(self)
        guard let dict = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw SyncError.encodingFailed
        }
        return dict
    }

    /// Decodes a SyncMessage from a WatchConnectivity dictionary.
    static func fromDictionary(_ dict: [String: Any]) throws -> SyncMessage {
        let data = try JSONSerialization.data(withJSONObject: dict)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(SyncMessage.self, from: data)
    }
}

enum SyncError: Error, LocalizedError {
    case encodingFailed
    case decodingFailed
    case sessionNotActivated
    case phoneNotReachable
    case transferFailed(String)

    var errorDescription: String? {
        switch self {
        case .encodingFailed:
            return "Failed to encode sync message"
        case .decodingFailed:
            return "Failed to decode sync message"
        case .sessionNotActivated:
            return "WatchConnectivity session not activated"
        case .phoneNotReachable:
            return "iPhone is not reachable"
        case .transferFailed(let reason):
            return "Transfer failed: \(reason)"
        }
    }
}
