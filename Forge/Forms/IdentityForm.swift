import SwiftUI

// MARK: - Form enum

enum IdentityForm: String, CaseIterable {
    case organism
    case core
    case ritual
    case terrain

    var displayName: String {
        switch self {
        case .organism: return "Organism"
        case .core:     return "Core"
        case .ritual:   return "Ritual"
        case .terrain:  return "Terrain"
        }
    }

    var tagline: String {
        switch self {
        case .organism: return "A living structure that breathes and grows with you"
        case .core:     return "Pure signal. Crystalline clarity."
        case .ritual:   return "Daily rhythm made visible"
        case .terrain:  return "Your identity as landscape"
        }
    }

    var accentHex: String {
        switch self {
        case .organism: return "30D158"
        case .core:     return "7B61FF"
        case .ritual:   return "FF9F0A"
        case .terrain:  return "64D2FF"
        }
    }

    var icon: String {
        switch self {
        case .organism: return "tree"
        case .core:     return "hexagon.fill"
        case .ritual:   return "moon.stars.fill"
        case .terrain:  return "mountain.2.fill"
        }
    }

    /// Only Organism is built; the rest are stubs in the chooser.
    var isAvailable: Bool { self == .organism }

    var sortIndex: Int {
        switch self { case .organism: return 0; case .core: return 1; case .ritual: return 2; case .terrain: return 3 }
    }
}

// MARK: - Persistence (UserDefaults — no SwiftData model change required)

extension IdentityForm {
    private static let udKey = "forge.identityForm.v1"

    static var saved: IdentityForm? {
        guard let raw = UserDefaults.standard.string(forKey: udKey) else { return nil }
        return IdentityForm(rawValue: raw)
    }

    func save() {
        UserDefaults.standard.set(rawValue, forKey: IdentityForm.udKey)
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: udKey)
    }
}

// MARK: - Renderer protocol
//
// Every Form is a renderer that reads DomainSignals + identity tree and produces
// a full-screen View. Adding a new Form = new type conforming to this protocol.
// Nothing else in the routing layer changes.

protocol IdentityFormRenderer: View {
    var identity: Identity { get }
    var signals: [DomainSignal] { get }
    var score: DailyScore { get }
    var report: AnalyticsReport { get }
    var nudges: [Nudge] { get }
}
