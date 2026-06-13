import Foundation
import WatchConnectivity

// MARK: - Shared snapshot type (must stay Codable-identical to ForgeWatch/WatchScoreModel.swift)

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

// MARK: - WatchSender

/// Pushes the current identity score snapshot to the paired watch app.
///
/// Strategy:
///  1. `updateApplicationContext` — always; watch reads this on launch even if the
///     phone is in background. Best-effort: silently drops if watch is unavailable.
///  2. `sendMessage` — when the watch session is reachable (foreground, paired).
///     Gives near-real-time updates when both apps are open.
///
/// No App Group required. No entitlements needed beyond WatchConnectivity.framework.
@MainActor
final class WatchSender: NSObject {

    static let shared = WatchSender()

    private var session: WCSession?

    private override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        let s = WCSession.default
        s.delegate = self
        s.activate()
        session = s
    }

    // MARK: - Send

    func send(identity: Identity, score: DailyScore) {
        guard let session, session.activationState == .activated else { return }

        let snapshot = WatchScoreSnapshot(
            total: score.total,
            domains: score.domainScores.map { d in
                .init(name: d.name, colorHex: d.colorHex, weight: d.weight, score: d.score)
            },
            identityName: identity.name,
            isRestDay: score.isRestDay,
            sentAt: .now
        )

        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        let payload: [String: Any] = ["snapshot": data]

        // Application context — persisted, available on watch launch
        try? session.updateApplicationContext(payload)

        // Live message — only when watch is reachable
        if session.isReachable {
            session.sendMessage(payload, replyHandler: nil, errorHandler: nil)
        }
    }
}

// MARK: - WCSessionDelegate (iPhone side)

extension WatchSender: WCSessionDelegate {
    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {}

    // Required on iOS (not watchOS)
    // These delegate methods exist only on iOS (not watchOS).
    #if os(iOS)
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
    #endif
}
