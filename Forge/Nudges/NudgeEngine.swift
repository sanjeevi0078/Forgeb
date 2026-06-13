import SwiftUI

// MARK: - Nudge type

struct Nudge: Identifiable {
    let id: UUID
    let kind: Kind
    let headline: String
    let body: String
    let priority: Int
    /// Structured facts — ready for a future AI layer to rephrase.
    let facts: [String: String]

    enum Kind: Hashable {
        case domainDeclining
        case bookPaceSlipped
        case identityImproving
        case sleepConsistency
        case workoutMomentum
        case restDay

        var systemImage: String {
            switch self {
            case .domainDeclining:   return "arrow.down.circle"
            case .bookPaceSlipped:   return "book.closed"
            case .identityImproving: return "arrow.up.right.circle.fill"
            case .sleepConsistency:  return "moon.zzz.fill"
            case .workoutMomentum:   return "figure.run.circle.fill"
            case .restDay:           return "moon.stars.fill"
            }
        }

        var color: Color {
            switch self {
            case .domainDeclining:   return .orange
            case .bookPaceSlipped:   return Color(hex: "FF9F0A") ?? .yellow
            case .identityImproving: return .green
            case .sleepConsistency:  return Color(hex: "64D2FF") ?? .cyan
            case .workoutMomentum:   return Color(hex: "30D158") ?? .green
            case .restDay:           return .white.opacity(0.7)
            }
        }
    }
}

// MARK: - Rules engine

/// Pure function: analytics report → typed nudges.
/// Tone: honest and motivating, never guilt-inducing.
/// Respects rest days — never scolds deliberate rest.
/// Structure allows a future AI layer to rephrase the `facts` into natural language.
enum NudgeEngine {

    static func generate(from report: AnalyticsReport, isRestDay: Bool) -> [Nudge] {
        guard !isRestDay else {
            return [Nudge(
                id: UUID(), kind: .restDay,
                headline: "Rest day — well deserved",
                body: "Recovery is part of the process, not a detour from it.",
                priority: 1, facts: [:]
            )]
        }

        var nudges: [Nudge] = []

        // ── Domain declining >25% ─────────────────────────────────────────────
        for trend in report.domainTrends
            where trend.direction == .down && trend.percentChange < -25 {
            nudges.append(Nudge(
                id: UUID(), kind: .domainDeclining,
                headline: "\(trend.domainName) trending down",
                body: "Down \(Int(abs(trend.percentChange)))% vs last week. One session tomorrow shifts the curve.",
                priority: 3,
                facts: [
                    "domain":      trend.domainName,
                    "change":      String(format: "%.0f%%", trend.percentChange),
                    "currentAvg":  String(format: "%.0f", trend.currentWeekAvg),
                    "priorAvg":    String(format: "%.0f", trend.priorWeekAvg),
                ]
            ))
        }

        // ── Book pace slipped ─────────────────────────────────────────────────
        for proj in report.bookProjections {
            let slip = Calendar.current
                .dateComponents([.day], from: proj.estimatedFinishDate, to: proj.slowedFinishDate)
                .day ?? 0
            guard slip >= 3 else { continue }
            nudges.append(Nudge(
                id: UUID(), kind: .bookPaceSlipped,
                headline: "Reading pace slipped",
                body: "At this pace \"\(proj.bookTitle)\" finishes \(slip) days later than projected.",
                priority: 2,
                facts: [
                    "book":        proj.bookTitle,
                    "slipDays":    "\(slip)",
                    "pagesPerDay": String(format: "%.1f", proj.effectivePagesPerDay),
                    "daysLeft":    "\(proj.daysToFinish)",
                ]
            ))
        }

        // ── Identity improving ────────────────────────────────────────────────
        if report.identityTrend.direction == .up && report.identityTrend.weekOverWeekChange > 8 {
            nudges.append(Nudge(
                id: UUID(), kind: .identityImproving,
                headline: "Strong week",
                body: "Identity score up \(Int(report.identityTrend.weekOverWeekChange))% vs last week. The system is working.",
                priority: 2,
                facts: [
                    "weekChange":  String(format: "%.0f%%", report.identityTrend.weekOverWeekChange),
                    "rollingAvg":  String(format: "%.0f", report.identityTrend.rollingAvg7Day),
                ]
            ))
        }

        return nudges.sorted { $0.priority > $1.priority }.prefix(3).map { $0 }
    }
}
