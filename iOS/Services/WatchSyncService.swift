import Foundation
import WatchConnectivity
import os.log

/// Service for syncing parking locations to Apple Watch via WatchConnectivity.
@MainActor
final class WatchSyncService: NSObject, ObservableObject {

    static let shared = WatchSyncService()

    @Published private(set) var isReachable = false
    @Published private(set) var lastSyncDate: Date?
    @Published private(set) var isSyncing = false

    private var session: WCSession?
    private let logger = Logger(subsystem: "com.parkie.app", category: "WatchSync")
    private let persistenceService = PersistenceService.shared
    private let imageStorage = ImageStorageService.shared

    override private init() {
        super.init()
        setupSession()
    }

    private func setupSession() {
        guard WCSession.isSupported() else {
            logger.info("WatchConnectivity not supported on this device")
            return
        }

        session = WCSession.default
        session?.delegate = self
        session?.activate()
        logger.info("WatchConnectivity session activation requested")
    }

    // MARK: - Public API

    /// Syncs all parking locations to the Watch.
    func syncToWatch() async throws {
        guard let session = session, session.activationState == .activated else {
            logger.warning("Session not activated, cannot sync")
            throw SyncError.sessionNotActivated
        }

        guard session.isReachable else {
            logger.info("Watch not reachable, sync will occur when available")
            // Use transferUserInfo for background delivery
            try await sendViaUserInfoTransfer()
            return
        }

        try await sendViaMessage()
    }

    /// Sends sync data via direct message (when watch is reachable).
    private func sendViaMessage() async throws {
        isSyncing = true
        defer { isSyncing = false }

        logger.info("Starting sync via message...")

        let dtos = try await persistenceService.createDTOsForSync(imageStorage: imageStorage)
        let message = try SyncMessage.syncPayload(locations: dtos)
        let dict = try message.toDictionary()

        logger.debug("Sending \(dtos.count) locations to watch")

        return try await withCheckedThrowingContinuation { continuation in
            session?.sendMessage(dict, replyHandler: { response in
                Task { @MainActor in
                    self.lastSyncDate = Date()
                    self.logger.info("Sync completed successfully")
                    continuation.resume()
                }
            }, errorHandler: { error in
                Task { @MainActor in
                    self.logger.error("Sync failed: \(error.localizedDescription)")
                    continuation.resume(throwing: SyncError.transferFailed(error.localizedDescription))
                }
            })
        }
    }

    /// Sends sync data via userInfo transfer (for background delivery).
    private func sendViaUserInfoTransfer() async throws {
        isSyncing = true
        defer { isSyncing = false }

        logger.info("Starting sync via userInfo transfer...")

        let dtos = try await persistenceService.createDTOsForSync(imageStorage: imageStorage)
        let message = try SyncMessage.syncPayload(locations: dtos)
        let dict = try message.toDictionary()

        session?.transferUserInfo(dict)
        lastSyncDate = Date()
        logger.info("UserInfo transfer queued with \(dtos.count) locations")
    }

    /// Handles sync request from Watch.
    private func handleSyncRequest() {
        Task {
            do {
                try await syncToWatch()
            } catch {
                logger.error("Failed to handle sync request: \(error.localizedDescription)")
            }
        }
    }
}

// MARK: - WCSessionDelegate

extension WatchSyncService: WCSessionDelegate {

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        Task { @MainActor in
            if let error = error {
                logger.error("Session activation failed: \(error.localizedDescription)")
                return
            }

            switch activationState {
            case .activated:
                logger.info("Session activated")
                isReachable = session.isReachable
            case .inactive:
                logger.info("Session inactive")
            case .notActivated:
                logger.info("Session not activated")
            @unknown default:
                break
            }
        }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {
        Task { @MainActor in
            logger.info("Session became inactive")
        }
    }

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        Task { @MainActor in
            logger.info("Session deactivated")
            // Reactivate for device switching
            session.activate()
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in
            isReachable = session.isReachable
            logger.info("Reachability changed: \(session.isReachable)")

            if session.isReachable {
                // Sync when watch becomes reachable
                handleSyncRequest()
            }
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
        Task { @MainActor in
            logger.debug("Received message from watch")

            do {
                let syncMessage = try SyncMessage.fromDictionary(message)

                switch syncMessage.type {
                case .requestSync:
                    logger.info("Watch requested sync")

                    // Perform sync
                    let dtos = try await persistenceService.createDTOsForSync(imageStorage: imageStorage)
                    let response = try SyncMessage.syncPayload(locations: dtos)
                    let responseDict = try response.toDictionary()

                    replyHandler(responseDict)
                    lastSyncDate = Date()
                    logger.info("Sent \(dtos.count) locations in reply")

                default:
                    logger.warning("Unexpected message type: \(syncMessage.type.rawValue)")
                    let errorResponse = try SyncMessage.error("Unexpected message type").toDictionary()
                    replyHandler(errorResponse)
                }
            } catch {
                logger.error("Failed to handle message: \(error.localizedDescription)")
                if let errorDict = try? SyncMessage.error(error.localizedDescription).toDictionary() {
                    replyHandler(errorDict)
                } else {
                    replyHandler([:])
                }
            }
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        Task { @MainActor in
            logger.debug("Received message without reply handler")

            do {
                let syncMessage = try SyncMessage.fromDictionary(message)

                if syncMessage.type == .requestSync {
                    handleSyncRequest()
                }
            } catch {
                logger.error("Failed to decode message: \(error.localizedDescription)")
            }
        }
    }
}
