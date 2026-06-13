import Foundation

// MARK: - Recommendation

/// A typed suggestion that the rules engine produces when a user adds a domain or habit.
///
/// Every field is a plain value — no imperative logic lives here.
/// A future AI layer can read `rationale` and rephrase it in the user's preferred tone.
struct Recommendation: Identifiable {
    let id = UUID()
    let domainID: String         // domain name this suggestion targets
    let habitName: String
    let habitDescription: String // one-line summary shown in the card
    let suggestedWeight: Int     // starter point weight (1–100)
    let rationale: String        // computed fact — ready for AI rephrasing
    let activityKind: ActivityKind

    enum ActivityKind: Equatable {
        case manual
        case book(title: String, totalPages: Int, dailyPageGoal: Int)
        case leetCode(dailyGoal: Int)
    }
}
