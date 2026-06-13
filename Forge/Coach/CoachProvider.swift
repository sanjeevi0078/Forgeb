import Foundation

// MARK: - Coach message

/// A typed coach message built from real computed analytics facts.
/// All three fields are always specific — never generic platitudes.
struct CoachMessage {
    /// Short headline (≤ 8 words). What the coach wants you to know right now.
    let headline: String
    /// 1-2 sentence observation grounded in data (trend, pace, streak, cross-domain insight).
    let observation: String
    /// Concrete suggestion for today — actionable, not generic.
    let suggestion: String
    /// The analytics facts this message was derived from — for logging, debugging, future AI.
    let sourceFacts: [String: String]
}

// MARK: - Protocol

/// Dependency-injected coach. Swap implementations at the ForgeApp injection site.
///
/// Current implementations:
///   TemplateCoachProvider  — free, now: wraps real facts in varied NL templates
///   FoundationModelCoachProvider — stub: on-device model, no API cost
///   ClaudeAPICoachProvider — stub: Claude API, full expressiveness
@MainActor
protocol CoachProvider: AnyObject {
    /// Generate a daily coaching message from today's analytics report and nudge set.
    /// Returns nil if there is not enough data to say something specific (e.g. first launch).
    func dailyMessage(report: AnalyticsReport, nudges: [Nudge], isRestDay: Bool) -> CoachMessage?
}

// MARK: - Active implementation alias (one-line swap)

typealias ActiveCoachProvider = TemplateCoachProvider
