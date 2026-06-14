import Foundation

/// Free, always-on coach.
/// Reads CoachFacts (real computed analytics) and wraps them in warm, varied natural-language
/// templates so the message never feels mechanical.
/// No network, no API key, no LLM required.
@MainActor
final class TemplateCoachProvider: CoachProvider {

    func coachMessage(from facts: CoachFacts) async -> CoachMessage? {
        if facts.isRestDay { return restDayMessage(facts) }
        guard !facts.domainTrends.isEmpty else { return nil }

        // Priority order — pick the most actionable thing to say:
        // 1. Worst decline ≥ 15% (most urgent)
        // 2. Best momentum gain ≥ 10% (reinforce what's working)
        // 3. Book pace slip ≥ 5 days (concrete deadline risk)
        // 4. Overall identity trend ±5% (week-in-review context)
        if let msg = declineMessage(facts)       { return msg }
        if let msg = momentumMessage(facts)      { return msg }
        if let msg = bookPaceMessage(facts)      { return msg }
        if let msg = identityTrendMessage(facts) { return msg }
        return nil
    }

    // MARK: - Rest day

    private func restDayMessage(_ facts: CoachFacts) -> CoachMessage {
        let variants: [(String, String, String?)] = [
            ("Recovery is the work.",
             "Every high-performer schedules rest — this is when habits consolidate.",
             "Sleep well, stay hydrated, come back stronger tomorrow."),
            ("Intentional rest.",
             "The organism rests tonight so the limbs can grow tomorrow.",
             "Let your body and mind recover fully."),
            ("Rest is productive.",
             "Consistency over time is the only thing that builds the organism. Rest is part of that.",
             nil),
        ]
        let (h, b, a) = variants[pick("restDay")]
        return CoachMessage(headline: h, body: b, suggestedAction: a)
    }

    // MARK: - Decline (most urgent)

    private func declineMessage(_ facts: CoachFacts) -> CoachMessage? {
        guard let domain = facts.highestLeverageDomain,
              let trend = facts.domainTrends.first(where: { $0.name == domain }),
              trend.direction == "down",
              abs(trend.percentChange) >= 15
        else { return nil }

        let drop    = Int(abs(trend.percentChange))
        let current = Int(trend.currentAvg)
        let prior   = Int(facts.domainTrends.first(where: { $0.name == domain })
                          .map { _ in trend.currentAvg / max(1 - trend.percentChange / 100, 0.01) } ?? trend.currentAvg)

        let headlines = [
            "\(domain) needs you today.",
            "Your \(domain) limb is curling in.",
            "\(domain) is trending the wrong way.",
        ]
        let bodies = [
            "\(domain) dropped \(drop)% this week — the limb is sleeping. One session today wakes it.",
            "Consistency in \(domain) fell \(drop)% vs last week (\(current) vs \(prior)). The curve still bends back.",
            "\(domain) is down \(drop)% week-over-week. It's not dead — it's waiting for you.",
        ]
        let actions = [
            "Pick the highest-value \(domain) habit and log it today.",
            "One \(domain) session today starts the recovery curve.",
            "Even a partial \(domain) session stops the decline.",
        ]
        return CoachMessage(
            headline: headlines[pick(domain + "dh")],
            body: bodies[pick(domain + "db")],
            suggestedAction: actions[pick(domain + "da")]
        )
    }

    // MARK: - Momentum

    private func momentumMessage(_ facts: CoachFacts) -> CoachMessage? {
        guard let best = facts.domainTrends
            .filter({ $0.direction == "up" && $0.percentChange >= 10 })
            .max(by: { $0.percentChange < $1.percentChange })
        else { return nil }

        let gain   = Int(best.percentChange)
        let domain = best.name

        let headlines = [
            "\(domain) is thriving.",
            "Strong \(domain) momentum.",
            "\(domain) is on a roll.",
        ]
        let bodies = [
            "\(domain) is up \(gain)% vs last week — the habit is sticking.",
            "You improved \(domain) by \(gain)% week-over-week. The limb is reaching.",
            "\(domain) consistency rose \(gain)% — keep this sequence alive.",
        ]
        let actions = [
            "Protect this streak — don't let today's \(domain) habit slip.",
            "Go slightly deeper in \(domain) today to compound the gain.",
            "One more \(domain) session today locks it in for the week.",
        ]
        return CoachMessage(
            headline: headlines[pick(domain + "mh")],
            body: bodies[pick(domain + "mb")],
            suggestedAction: actions[pick(domain + "ma")]
        )
    }

    // MARK: - Book pace

    private func bookPaceMessage(_ facts: CoachFacts) -> CoachMessage? {
        guard let slip = facts.bookPaceSlip, slip.slipDays >= 5 else { return nil }
        let pages = Int(slip.pagesPerDay)
        return CoachMessage(
            headline: "Reading pace slipping.",
            body: "At \(pages) pages/day, \"\(slip.title)\" finishes \(slip.slipDays) days late.",
            suggestedAction: "Read 30 pages today to get back on track."
        )
    }

    // MARK: - Identity trend

    private func identityTrendMessage(_ facts: CoachFacts) -> CoachMessage? {
        let delta = abs(facts.identityTrend.percentChange)
        guard delta >= 5 else { return nil }
        let avg   = Int(facts.identityTrend.rollingAvg)
        let d     = Int(delta)

        if facts.identityTrend.direction == "up" {
            let headlines = ["Strong week overall.", "You're building.", "The organism grows."]
            let bodies    = [
                "Identity score up \(d)% vs last week — 7-day avg is \(avg). The system is working.",
                "Up \(d)% week-over-week. Every limb you tended this week compounded.",
                "7-day average: \(avg). You rose \(d)% vs last week. This is how it happens.",
            ]
            return CoachMessage(
                headline: headlines[pick("itrendUp-h")],
                body: bodies[pick("itrendUp-b")],
                suggestedAction: "Keep the system running today — don't break the streak."
            )
        } else {
            let headlines = ["Down \(d)% this week.", "The organism needs you.", "Tend the roots."]
            let bodies    = [
                "7-day average is \(avg), down \(d)% from last week. A few strong sessions flips this.",
                "Identity score down \(d)% vs last week. The limbs are waiting — not gone.",
                "Down \(d)% week-over-week. Focus on your two highest-weight domains.",
            ]
            return CoachMessage(
                headline: headlines[pick("itrendDown-h")],
                body: bodies[pick("itrendDown-b")],
                suggestedAction: "Focus on your two highest-weight domains today to reverse the trend."
            )
        }
    }

    // MARK: - Deterministic template picker (stable per key+day, varies day-to-day)

    private func pick(_ key: String) -> Int {
        let dayOrd = Calendar.current.ordinality(of: .day, in: .era, for: .now) ?? 1
        var x = UInt64(bitPattern: Int64(key.hashValue &* 6_364_136_223_846_793_005
                                        &+ dayOrd &* 1_442_695_040_888_963_407))
        x ^= x >> 33; x = x &* 0xff51afd7ed558ccd; x ^= x >> 33
        return Int(x % 3)
    }
}
