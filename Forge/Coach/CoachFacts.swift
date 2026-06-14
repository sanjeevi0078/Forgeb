import Foundation

// MARK: - CoachFacts
// Typed, Codable struct built from existing analytics pipeline.
// Passed to every CoachProvider — TemplateCoachProvider reads it locally,
// RemoteCoachProvider serialises it to JSON and posts it to a proxy.
// No SwiftData models cross this boundary — only plain value types.

struct CoachFacts: Codable {
    let isRestDay: Bool
    let identityScore: Double                   // today's total 0–100
    let identityTrend: TrendSummary
    let domainTrends: [DomainSummary]
    let thrivingDomains: [String]               // vitality-equivalent ≥ 70% avg
    let dormantDomains: [String]                // vitality-equivalent < 30% avg
    let highestLeverageDomain: String?          // worst-declining domain name
    let topNudge: NudgeSummary?
    let bookPaceSlip: BookSlipSummary?

    struct TrendSummary: Codable {
        let direction: String    // "up" | "down" | "flat"
        let percentChange: Double
        let rollingAvg: Double
    }

    struct DomainSummary: Codable {
        let name: String
        let colorHex: String
        let currentAvg: Double
        let direction: String
        let percentChange: Double
    }

    struct NudgeSummary: Codable {
        let kind: String
        let headline: String
        let facts: [String: String]
    }

    struct BookSlipSummary: Codable {
        let title: String
        let slipDays: Int
        let pagesPerDay: Double
    }
}

// MARK: - Builder

extension CoachFacts {
    /// Build CoachFacts from the existing analytics pipeline outputs.
    /// Called once per render cycle; results passed to the provider.
    static func build(
        report: AnalyticsReport,
        nudges: [Nudge],
        identityScore: Double,
        isRestDay: Bool
    ) -> CoachFacts {
        let domainSummaries = report.domainTrends.map { t in
            DomainSummary(
                name: t.domainName,
                colorHex: t.colorHex,
                currentAvg: t.currentWeekAvg,
                direction: directionString(t.direction),
                percentChange: t.percentChange
            )
        }

        let thriving = report.domainTrends
            .filter { $0.currentWeekAvg >= 70 }
            .map { $0.domainName }

        let dormant = report.domainTrends
            .filter { $0.currentWeekAvg < 30 && !isRestDay }
            .map { $0.domainName }

        let worstDecline = report.domainTrends
            .filter { $0.direction == .down }
            .min(by: { $0.percentChange < $1.percentChange })

        let topNudge = nudges.first.map { n in
            NudgeSummary(kind: String(describing: n.kind), headline: n.headline, facts: n.facts)
        }

        let worstBook: BookSlipSummary? = report.bookProjections
            .compactMap { proj -> (slip: Int, summary: BookSlipSummary)? in
                let cal = Calendar.current
                let slip = cal.dateComponents([.day], from: proj.estimatedFinishDate,
                                              to: proj.slowedFinishDate).day ?? 0
                guard slip >= 3 else { return nil }
                return (slip, BookSlipSummary(
                    title: proj.bookTitle,
                    slipDays: slip,
                    pagesPerDay: proj.effectivePagesPerDay
                ))
            }
            .max(by: { $0.slip < $1.slip })
            .map { $0.summary }

        return CoachFacts(
            isRestDay: isRestDay,
            identityScore: identityScore,
            identityTrend: TrendSummary(
                direction: directionString(report.identityTrend.direction),
                percentChange: report.identityTrend.weekOverWeekChange,
                rollingAvg: report.identityTrend.rollingAvg7Day
            ),
            domainTrends: domainSummaries,
            thrivingDomains: thriving,
            dormantDomains: dormant,
            highestLeverageDomain: worstDecline?.domainName,
            topNudge: topNudge,
            bookPaceSlip: worstBook
        )
    }

    private static func directionString(_ d: DomainTrend.Direction) -> String {
        switch d { case .up: return "up"; case .down: return "down"; case .flat: return "flat" }
    }

    private static func directionString(_ d: IdentityTrend.Direction) -> String {
        switch d { case .up: return "up"; case .down: return "down"; case .flat: return "flat" }
    }
}
