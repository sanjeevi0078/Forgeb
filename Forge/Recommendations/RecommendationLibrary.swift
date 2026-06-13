import Foundation

// MARK: - Recommendation Library

/// Static curated library: domain name → ordered list of habit suggestions.
///
/// Structure contract (for AI readiness):
///   - `habitName` is the insertable label — never auto-generate names.
///   - `rationale` is a fact-sentence that an AI layer can rephrase into natural language.
///   - `suggestedWeight` is a starter — the user can adjust before accepting.
///   - Weights within a domain's suggestions intentionally exceed 100 so the user
///     picks a subset; the engine never forces a full set on anyone.
///
/// Tone: encouraging accelerator, never prescriptive.
enum RecommendationLibrary {

    // MARK: - Public API

    /// Returns up to `limit` suggestions for `domainName`.
    /// Matches are case-insensitive; partial prefix match is tried if exact fails.
    static func suggestions(for domainName: String, limit: Int = 3) -> [Recommendation] {
        let key = domainName.trimmingCharacters(in: .whitespaces).lowercased()
        let matches = library.first(where: { $0.key.lowercased() == key })?.value
            ?? partialMatch(key: key)
            ?? []
        return Array(matches.prefix(limit))
    }

    // MARK: - Fuzzy match

    private static func partialMatch(key: String) -> [Recommendation]? {
        guard !key.isEmpty else { return nil }
        return library.first(where: { $0.key.lowercased().hasPrefix(key) })?.value
    }

    // MARK: - Library data

    private static let library: [String: [Recommendation]] = [

        "Research": [
            Recommendation(
                domainID: "Research",
                habitName: "Read a research paper",
                habitDescription: "One paper a day builds citation depth fast",
                suggestedWeight: 60,
                rationale: "Researchers who read daily cite 3× more relevant prior work",
                activityKind: .manual
            ),
            Recommendation(
                domainID: "Research",
                habitName: "Write research notes",
                habitDescription: "Active recall cements what you read",
                suggestedWeight: 40,
                rationale: "Writing notes after reading doubles long-term retention",
                activityKind: .manual
            ),
            Recommendation(
                domainID: "Research",
                habitName: "Reproduce a result",
                habitDescription: "Implementing a paper's method reveals hidden details",
                suggestedWeight: 50,
                rationale: "Reproduction is the fastest path from reading to understanding",
                activityKind: .manual
            ),
        ],

        "Learning": [
            Recommendation(
                domainID: "Learning",
                habitName: "Watch a lecture",
                habitDescription: "Structured exposure to new concepts",
                suggestedWeight: 50,
                rationale: "Consistent video learning adds ~40 concepts/month at 1 lecture/day",
                activityKind: .manual
            ),
            Recommendation(
                domainID: "Learning",
                habitName: "Implement a concept",
                habitDescription: "Turn theory into working code",
                suggestedWeight: 50,
                rationale: "Implementation cements understanding better than passive review",
                activityKind: .manual
            ),
            Recommendation(
                domainID: "Learning",
                habitName: "Write a summary",
                habitDescription: "Explain what you learned in plain language",
                suggestedWeight: 30,
                rationale: "Summarising in your own words surfaces gaps in understanding",
                activityKind: .manual
            ),
        ],

        "Coding": [
            Recommendation(
                domainID: "Coding",
                habitName: "Solve 2 LeetCode problems",
                habitDescription: "Daily algorithmic practice builds pattern recognition",
                suggestedWeight: 50,
                rationale: "2 problems/day compounds to 60+ problems/month — a real edge",
                activityKind: .leetCode(dailyGoal: 2)
            ),
            Recommendation(
                domainID: "Coding",
                habitName: "Work on AI project",
                habitDescription: "Apply skills to something you own",
                suggestedWeight: 50,
                rationale: "Project work turns abstract knowledge into portfolio-ready output",
                activityKind: .manual
            ),
            Recommendation(
                domainID: "Coding",
                habitName: "Review or write tests",
                habitDescription: "Tests make refactoring fearless",
                suggestedWeight: 30,
                rationale: "A tested codebase ships faster and breaks less in production",
                activityKind: .manual
            ),
        ],

        "Reading": [
            Recommendation(
                domainID: "Reading",
                habitName: "Read Deep Learning (30 pages)",
                habitDescription: "The canonical ML textbook at a steady pace",
                suggestedWeight: 100,
                rationale: "30 pages/day finishes the 800-page book in ~27 days",
                activityKind: .book(title: "Deep Learning", totalPages: 800, dailyPageGoal: 30)
            ),
            Recommendation(
                domainID: "Reading",
                habitName: "Read a book (20 pages)",
                habitDescription: "Any book — consistency matters more than speed",
                suggestedWeight: 100,
                rationale: "20 pages/day is 20+ books per year at a comfortable pace",
                activityKind: .book(title: "Current Book", totalPages: 300, dailyPageGoal: 20)
            ),
        ],

        "Fitness": [
            Recommendation(
                domainID: "Fitness",
                habitName: "Work out 30+ minutes",
                habitDescription: "Any modality — strength, cardio, or mobility",
                suggestedWeight: 70,
                rationale: "150 min/week of moderate exercise is the WHO baseline for longevity",
                activityKind: .manual
            ),
            Recommendation(
                domainID: "Fitness",
                habitName: "Walk 10k steps",
                habitDescription: "The simplest form of daily movement",
                suggestedWeight: 30,
                rationale: "10k steps correlates with measurable cardiovascular benefit",
                activityKind: .manual
            ),
            Recommendation(
                domainID: "Fitness",
                habitName: "Stretch or mobility work",
                habitDescription: "5–10 min keeps joints healthy for long-term training",
                suggestedWeight: 20,
                rationale: "Consistent mobility work reduces injury risk significantly",
                activityKind: .manual
            ),
        ],

        "Sleep": [
            Recommendation(
                domainID: "Sleep",
                habitName: "Sleep 8 hours",
                habitDescription: "The non-negotiable foundation of cognitive performance",
                suggestedWeight: 100,
                rationale: "Sleep below 7h cuts next-day memory consolidation by ~40%",
                activityKind: .manual
            ),
            Recommendation(
                domainID: "Sleep",
                habitName: "No screens 30 min before bed",
                habitDescription: "Blue light suppresses melatonin onset",
                suggestedWeight: 40,
                rationale: "Screen cutoffs advance sleep onset by ~15 min on average",
                activityKind: .manual
            ),
        ],

        "Networking": [
            Recommendation(
                domainID: "Networking",
                habitName: "Send 2 cold emails / DMs",
                habitDescription: "Compound outreach builds a warm network over months",
                suggestedWeight: 60,
                rationale: "2 outreaches/day is 60/month — a high-signal research network in a year",
                activityKind: .manual
            ),
            Recommendation(
                domainID: "Networking",
                habitName: "Schedule a coffee chat",
                habitDescription: "Relationships are built in conversations, not inboxes",
                suggestedWeight: 40,
                rationale: "One conversation/week surfaces opportunities invisible to solo work",
                activityKind: .manual
            ),
            Recommendation(
                domainID: "Networking",
                habitName: "Share something publicly",
                habitDescription: "Post a finding, note, or update online",
                suggestedWeight: 30,
                rationale: "Public writing makes inbound connections 5–10× higher than outbound alone",
                activityKind: .manual
            ),
        ],
    ]
}
