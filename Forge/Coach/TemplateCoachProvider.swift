import Foundation

/// Free, always-on coach. Uses the real computed analytics facts and varies phrasing
/// across a set of templates so the message doesn't feel mechanical.
/// No API, no LLM, no internet required.
@MainActor
final class TemplateCoachProvider: CoachProvider {

    func dailyMessage(report: AnalyticsReport, nudges: [Nudge], isRestDay: Bool) -> CoachMessage? {
        if isRestDay { return restDayMessage() }
        guard !report.isEmpty else { return nil }

        // Priority order for the primary message:
        // 1. Biggest domain decline (most urgent)
        // 2. Biggest domain improvement (reinforce momentum)
        // 3. Book pace slip (concrete deadline risk)
        // 4. Identity trend (week-over-week context)

        if let msg = declineMessage(report: report)     { return msg }
        if let msg = momentumMessage(report: report)    { return msg }
        if let msg = bookPaceMessage(report: report)    { return msg }
        if let msg = identityTrendMessage(report: report) { return msg }
        return nil
    }

    // MARK: - Rest day

    private func restDayMessage() -> CoachMessage {
        CoachMessage(
            headline: "Recovery is the work.",
            observation: "Every high-performer schedules recovery — it's when the habits consolidate.",
            suggestion: "Use today to sleep well, stay hydrated, and come back stronger tomorrow.",
            sourceFacts: ["type": "restDay"]
        )
    }

    // MARK: - Decline (most urgent)

    private func declineMessage(report: AnalyticsReport) -> CoachMessage? {
        guard let worst = report.domainTrends
            .filter({ $0.direction == .down })
            .min(by: { $0.percentChange < $1.percentChange }) else { return nil }
        guard abs(worst.percentChange) >= 15 else { return nil }

        let drop   = Int(abs(worst.percentChange))
        let domain = worst.domainName
        let prior  = Int(worst.priorWeekAvg)
        let now    = Int(worst.currentWeekAvg)

        let headlines = [
            "\(domain) needs attention today.",
            "Your \(domain) limb is weakening.",
            "\(domain) is trending the wrong way.",
        ]
        let observations = [
            "\(domain) dropped \(drop)% this week — \(now) vs \(prior) last week.",
            "Last week you averaged \(prior) in \(domain); this week it's \(now).",
            "\(domain) consistency fell \(drop)% compared to last week.",
        ]
        let suggestions = [
            "One session in \(domain) today shifts the curve back up.",
            "Pick the highest-value \(domain) habit and log it today.",
            "Even a partial \(domain) session stops the decline.",
        ]

        return CoachMessage(
            headline: headlines[pick(domain + "h")],
            observation: observations[pick(domain + "o")],
            suggestion: suggestions[pick(domain + "s")],
            sourceFacts: [
                "type":    "decline",
                "domain":  domain,
                "drop":    "\(drop)%",
                "current": "\(now)",
                "prior":   "\(prior)",
            ]
        )
    }

    // MARK: - Momentum (positive reinforcement)

    private func momentumMessage(report: AnalyticsReport) -> CoachMessage? {
        guard let best = report.domainTrends
            .filter({ $0.direction == .up && $0.percentChange >= 10 })
            .max(by: { $0.percentChange < $1.percentChange }) else { return nil }

        let gain   = Int(best.percentChange)
        let domain = best.domainName

        let headlines = [
            "\(domain) is thriving.",
            "Strong \(domain) momentum.",
            "\(domain) is on a roll.",
        ]
        let observations = [
            "\(domain) is up \(gain)% vs last week — the habit is sticking.",
            "You improved \(domain) by \(gain)% week-over-week.",
            "\(domain) consistency rose \(gain)% — keep this sequence going.",
        ]
        let suggestions = [
            "Protect this streak — don't let today's \(domain) habit slip.",
            "Stack on the momentum: go slightly deeper in \(domain) today.",
            "Consistency compounds. One more \(domain) session today locks it in.",
        ]

        return CoachMessage(
            headline: headlines[pick(domain + "mh")],
            observation: observations[pick(domain + "mo")],
            suggestion: suggestions[pick(domain + "ms")],
            sourceFacts: [
                "type":   "momentum",
                "domain": domain,
                "gain":   "\(gain)%",
            ]
        )
    }

    // MARK: - Book pace

    private func bookPaceMessage(report: AnalyticsReport) -> CoachMessage? {
        guard let proj = report.bookProjections.first(where: {
            let slip = Calendar.current
                .dateComponents([.day], from: $0.estimatedFinishDate, to: $0.slowedFinishDate).day ?? 0
            return slip >= 5
        }) else { return nil }

        let slip  = Calendar.current
            .dateComponents([.day], from: proj.estimatedFinishDate, to: proj.slowedFinishDate).day ?? 0
        let pages = Int(proj.effectivePagesPerDay)
        let title = proj.bookTitle

        return CoachMessage(
            headline: "Reading pace slipped.",
            observation: "At \(pages) pages/day, \"\(title)\" finishes \(slip) days late.",
            suggestion: "Read 30 pages today to get back on schedule.",
            sourceFacts: [
                "type":        "bookPace",
                "book":        title,
                "slipDays":   "\(slip)",
                "pagesPerDay": "\(pages)",
            ]
        )
    }

    // MARK: - Identity trend

    private func identityTrendMessage(report: AnalyticsReport) -> CoachMessage? {
        let trend = report.identityTrend
        let avg   = Int(trend.rollingAvg7Day)
        let delta = Int(abs(trend.weekOverWeekChange))
        guard delta >= 5 else { return nil }

        if trend.direction == .up {
            return CoachMessage(
                headline: "Strong week overall.",
                observation: "Identity score up \(delta)% vs last week — 7-day avg is \(avg).",
                suggestion: "You're building real momentum. Keep the system running today.",
                sourceFacts: ["type": "identityUp", "delta": "\(delta)%", "avg": "\(avg)"]
            )
        } else {
            return CoachMessage(
                headline: "Down \(delta)% this week.",
                observation: "7-day identity average is \(avg), down \(delta)% from last week.",
                suggestion: "Focus on your two highest-weight domains today to reverse the trend.",
                sourceFacts: ["type": "identityDown", "delta": "\(delta)%", "avg": "\(avg)"]
            )
        }
    }

    // MARK: - Deterministic template picker (stable per domain+day, varies day-to-day)

    private func pick(_ key: String) -> Int {
        let dayOrd = Calendar.current.ordinality(of: .day, in: .era, for: .now) ?? 1
        var x = UInt64(bitPattern: Int64(key.hashValue &* 6_364_136_223_846_793_005
                                        &+ dayOrd &* 1_442_695_040_888_963_407))
        x ^= x >> 33; x = x &* 0xff51afd7ed558ccd; x ^= x >> 33
        return Int(x % 3)
    }
}
