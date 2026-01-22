import Foundation
import WatchConnectivity
import WatchKit
import os.log

/// Manages WatchConnectivity sync on the Watch side.
@MainActor
final class WatchSyncManager: NSObject, ObservableObject {

    static let shared = WatchSyncManager()

    @Published private(set) var isPhoneReachable = false
    @Published private(set) var isSyncing = false
    @Published private(set) var lastSyncDate: Date?
    @Published private(set) var locations: [ParkingLocationDTO] = []

    private var session: WCSession?
    private let logger = Logger(subsystem: "com.parkie.app.watchkitapp", category: "SyncManager")
    private let cacheService = WatchCacheService.shared

    override private init() {
        super.init()

        Task {
            lastSyncDate = await cacheService.getLastSyncDate()
            locations = await cacheService.getAllLocations()
        }

        setupSession()
    }

    private func setupSession() {
        guard WCSession.isSupported() else {
            logger.warning("WatchConnectivity not supported")
            return
        }

        session = WCSession.default
        session?.delegate = self
        session?.activate()
        logger.info("WatchConnectivity session activation requested")
    }

    // MARK: - Public API

    /// Requests a sync from the iPhone.
    func requestSync() {
        guard let session = session, session.activationState == .activated else {
            logger.warning("Session not activated")
            return
        }

        guard session.isReachable else {
            logger.info("iPhone not reachable")
            return
        }

        isSyncing = true
        logger.info("Requesting sync from iPhone...")

        do {
            let message = SyncMessage.requestSync()
            let dict = try message.toDictionary()

            session.sendMessage(dict, replyHandler: { [weak self] response in
                Task { @MainActor in
                    self?.handleSyncResponse(response)
                }
            }, errorHandler: { [weak self] error in
                Task { @MainActor in
                    self?.logger.error("Sync request failed: \(error.localizedDescription)")
                    self?.isSyncing = false
                }
            })
        } catch {
            logger.error("Failed to create sync request: \(error.localizedDescription)")
            isSyncing = false
        }
    }

    /// Handles sync response from iPhone.
    private func handleSyncResponse(_ response: [String: Any]) {
        Task {
            do {
                let message = try SyncMessage.fromDictionary(response)

                switch message.type {
                case .syncPayload:
                    let newLocations = try message.decodeLocations()
                    await cacheService.updateCache(with: newLocations)

                    await MainActor.run {
                        self.locations = newLocations.map { $0.withoutPhotoData() }
                        self.lastSyncDate = Date()
                        self.isSyncing = false
                    }

                    logger.info("Sync completed: \(newLocations.count) locations")

                case .error:
                    logger.error("Sync error: \(message.errorMessage ?? "Unknown error")")
                    await MainActor.run {
                        self.isSyncing = false
                    }

                default:
                    logger.warning("Unexpected response type: \(message.type.rawValue)")
                    await MainActor.run {
                        self.isSyncing = false
                    }
                }
            } catch {
                logger.error("Failed to handle sync response: \(error.localizedDescription)")
                await MainActor.run {
                    self.isSyncing = false
                }
            }
        }
    }

    /// Reloads locations from cache.
    func reloadFromCache() async {
        let cached = await cacheService.getAllLocations()
        locations = cached
        lastSyncDate = await cacheService.getLastSyncDate()
    }

    /// Schedules a background refresh.
    func scheduleBackgroundRefresh() {
        let preferredDate = Date(timeIntervalSinceNow: 60 * 60) // 1 hour from now

        WKApplication.shared().scheduleBackgroundRefresh(
            withPreferredDate: preferredDate,
            userInfo: nil
        ) { error in
            if let error = error {
                self.logger.error("Failed to schedule background refresh: \(error.localizedDescription)")
            } else {
                self.logger.info("Background refresh scheduled for \(preferredDate)")
            }
        }
    }
}

// MARK: - WCSessionDelegate

extension WatchSyncManager: WCSessionDelegate {

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        Task { @MainActor in
            if let error = error {
                logger.error("Session activation failed: \(error.localizedDescription)")
                return
            }

            switch activationState {
            case .activated:
                logger.info("Session activated")
                isPhoneReachable = session.isReachable

                // Request sync on activation
                if session.isReachable {
                    requestSync()
                }

            case .inactive:
                logger.info("Session inactive")

            case .notActivated:
                logger.info("Session not activated")

            @unknown default:
                break
            }
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in
            isPhoneReachable = session.isReachable
            logger.info("Phone reachability changed: \(session.isReachable)")

            if session.isReachable {
                requestSync()
            }
        }
    }

    // Handle incoming messages from iPhone
    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        Task { @MainActor in
            logger.debug("Received message from iPhone")

            do {
                let syncMessage = try SyncMessage.fromDictionary(message)

                if syncMessage.type == .syncPayload {
                    handleSyncResponse(message)
                }
            } catch {
                logger.error("Failed to decode message: \(error.localizedDescription)")
            }
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
        Task { @MainActor in
            logger.debug("Received message with reply handler")

            do {
                let syncMessage = try SyncMessage.fromDictionary(message)

                if syncMessage.type == .syncPayload {
                    handleSyncResponse(message)
                    let ack = try SyncMessage.syncComplete().toDictionary()
                    replyHandler(ack)
                } else {
                    replyHandler([:])
                }
            } catch {
                logger.error("Failed to handle message: \(error.localizedDescription)")
                replyHandler([:])
            }
        }
    }

    // Handle userInfo transfers (background delivery)
    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        Task { @MainActor in
            logger.info("Received userInfo transfer")
            handleSyncResponse(userInfo)
        }
    }
}
