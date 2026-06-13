import Foundation

// MARK: - FoundationModelCoachProvider (stub — on-device, no API cost)

/// TODO: Implement using Apple's Foundation Models framework (iOS 18+).
/// Same protocol as TemplateCoachProvider — swap the typealias in CoachProvider.swift.
/// Benefit over template: more natural phrasing, handles edge cases gracefully.
@MainActor
final class FoundationModelCoachProvider: CoachProvider {

    func dailyMessage(report: AnalyticsReport, nudges: [Nudge], isRestDay: Bool) -> CoachMessage? {
        // TODO: Build a structured prompt from report + nudges and run it through
        // the on-device Foundation model. Return nil on error so UI falls back gracefully.
        return nil
    }
}

// MARK: - ClaudeAPICoachProvider (stub — full expressiveness, API cost)

/// TODO: Implement using the Anthropic API (claude-sonnet-4-6 or later).
/// Send structured analytics facts as tool-use context; receive typed CoachMessage back.
/// Gate behind user opt-in (paid feature). Swap typealias in CoachProvider.swift to activate.
@MainActor
final class ClaudeAPICoachProvider: CoachProvider {

    // TODO: inject API key via environment / secure storage — never hard-code.

    func dailyMessage(report: AnalyticsReport, nudges: [Nudge], isRestDay: Bool) -> CoachMessage? {
        // TODO: async network call → Anthropic messages endpoint.
        // Parse JSON response into CoachMessage. Cache for 24h to avoid redundant API calls.
        return nil
    }
}
