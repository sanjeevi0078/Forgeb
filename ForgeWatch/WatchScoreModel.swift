import Foundation
import WatchConnectivity

// MARK: - Score snapshot (Codable-identical to Forge/Watch/WatchSender.swift)

struct WatchScoreSnapshot: Codable {
    struct DomainSlice: Codable {
        let name: String
        let colorHex: String
        let weight: Int
        let score: Double
    }
    let total: Double
    let domains: [DomainSlice]
    let identityName: String
    let isRestDay: Bool
    let sentAt: Date
}

// MARK: - Observable model for the watch UI

@MainActor
final class WatchScoreModel: NSObject, ObservableObject {
    @Published var snapshot: WatchScoreSnapshot?
    @Published var isReachable = false

    private var session: WCSession?

    override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        let s = WCSession.default
        s.delegate = self
        s.activate()
        session = s
    }
}

// MARK: - WCSessionDelegate

extension WatchScoreModel: WCSessionDelegate {

    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        Task { @MainActor in
            self.isReachable = session.isReachable
        }
    }

    // Receives messages sent via session.sendMessage (foreground)
    nonisolated func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any]
    ) {
        decodeAndPublish(message)
    }

    nonisolated func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        decodeAndPublish(message)
        replyHandler([:])
    }

    // Receives context sent via session.updateApplicationContext (background/launch)
    nonisolated func session(
        _ session: WCSession,
        didReceiveApplicationContext applicationContext: [String: Any]
    ) {
        decodeAndPublish(applicationContext)
    }

    // Receives user info sent via session.transferUserInfo (queued)
    nonisolated func session(
        _ session: WCSession,
        didReceiveUserInfo userInfo: [String: Any] = [:]
    ) {
        decodeAndPublish(userInfo)
    }

    private nonisolated func decodeAndPublish(_ dict: [String: Any]) {
        guard let data = dict["snapshot"] as? Data,
              let snap = try? JSONDecoder().decode(WatchScoreSnapshot.self, from: data)
        else { return }
        Task { @MainActor in
            self.snapshot = snap
        }
    }
}
