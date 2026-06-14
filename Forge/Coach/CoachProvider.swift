import Foundation

// MARK: - CoachMessage

/// A typed coaching message derived from real computed analytics facts.
struct CoachMessage {
    /// Short, punchy headline (≤ 8 words). The one thing the coach wants you to know.
    let headline: String
    /// 1–2 sentence observation grounded in data. Specific, never generic.
    let body: String
    /// Optional concrete action for today. nil when no single action is clearly highest-leverage.
    let suggestedAction: String?
}

// MARK: - CoachProvider protocol

/// Dependency-injected coach. Swap the ActiveCoachProvider typealias to change implementation.
///
/// Implementations:
///   TemplateCoachProvider  — free, always-on; no network, no API key
///   RemoteCoachProvider    — posts CoachFacts JSON to a configurable proxy; falls back to Template
@MainActor
protocol CoachProvider: AnyObject {
    /// Generate today's coaching message from typed analytics facts.
    /// Returns nil only if there is genuinely no data yet (e.g., day 0 onboarding).
    func coachMessage(from facts: CoachFacts) async -> CoachMessage?
}

// MARK: - Active implementation (one-line swap)

typealias ActiveCoachProvider = TemplateCoachProvider
