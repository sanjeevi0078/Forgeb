import Foundation

struct DomainScore: Identifiable {
    let id: String        // domain name — stable within a session
    let name: String
    let colorHex: String
    let weight: Int
    let score: Double     // 0–100
}

struct DailyScore {
    let total: Double     // 0–100, weight-averaged across domains
    let domainScores: [DomainScore]
    let isRestDay: Bool

    static let zero = DailyScore(total: 0, domainScores: [], isRestDay: false)
    static let restDay = DailyScore(total: 0, domainScores: [], isRestDay: true)
}

// MARK: - Phase 4 canonical scorer (signal-based)

/// Signal-based scoring — the canonical Phase 4 path.
///
/// Takes pre-merged DomainSignals from SignalNormalizer. The function is
/// completely ignorant of signal source (.manualCheckIn vs .mockData vs .liveSensor).
/// Supports fractional completion: a 0.9 value for a 100-pt habit earns 90 pts.
///
/// Equivalence guarantee (see SignalPipelineTests):
///   computeScore(domains:signals:date:) produces the same total as
///   computeScore(domains:date:) when signals are derived from the same HabitLogs.
func computeScore(domains: [Domain], signals: [DomainSignal], date: Date, isRestDay: Bool = false) -> DailyScore {
    guard !isRestDay else { return .restDay }	    

    let cal          = Calendar.current
    let daySignals   = signals.filter { cal.isDate($0.date, inSameDayAs: date) }

    var scores: [DomainScore] = []
    var totalWeight = 0
    var weightedSum = 0.0

    for domain in domains {
        let habits = domain.habits
        guard !habits.isEmpty else { continue }

        let totalPoints = habits.reduce(0) { $0 + $1.pointWeight }
        var earned = 0.0

        for habit in habits {
            // Take the highest-value signal for this habit today (normalizer may have merged multiple)
            let completion = daySignals
                .filter { $0.domainID == domain.name && $0.habitID == habit.name }
                .map(\.value)
                .max() ?? 0.0
            earned += completion * Double(habit.pointWeight)
        }

        let pct = totalPoints > 0 ? earned / Double(totalPoints) * 100 : 0
        scores.append(DomainScore(id: domain.name, name: domain.name,
                                  colorHex: domain.colorHex, weight: domain.weight, score: pct))
        totalWeight += domain.weight
        weightedSum += pct * Double(domain.weight)
    }

    return DailyScore(
        total: totalWeight > 0 ? weightedSum / Double(totalWeight) : 0,
        domainScores: scores,
        isRestDay: false
    )
}

// MARK: - Legacy scorer (HabitLog-based, kept for backward-compat with existing tests)

/// Pure scoring function — reads model objects, never writes.
func computeScore(domains: [Domain], date: Date, isRestDay: Bool = false) -> DailyScore {
    guard !isRestDay else { return .restDay }
    guard !domains.isEmpty else { return .zero }

    var scores: [DomainScore] = []
    var totalWeight = 0
    var weightedSum = 0.0

    for domain in domains {
        let habits = domain.habits
        guard !habits.isEmpty else { continue }

        let total = habits.reduce(0) { $0 + $1.pointWeight }
        let done = habits
            .filter { $0.isComplete(on: date) }
            .reduce(0) { $0 + $1.pointWeight }

        let domainPct = total > 0 ? Double(done) / Double(total) * 100 : 0
        scores.append(DomainScore(
            id: domain.name,
            name: domain.name,
            colorHex: domain.colorHex,
            weight: domain.weight,
            score: domainPct
        ))
        totalWeight += domain.weight
        weightedSum += domainPct * Double(domain.weight)
    }

    let total = totalWeight > 0 ? weightedSum / Double(totalWeight) : 0
    return DailyScore(total: total, domainScores: scores, isRestDay: false)
}
