import Foundation
import Observation

// MARK: - SignalNormalizer

/// The single funnel point for all data entering the app.
///
/// Responsibilities:
///  1. Pull signals from the injected DataSource (mock or live).
///  2. Merge with manual-check-off signals derived from SwiftData HabitLogs.
///  3. Deduplicate: for the same (domain, habit, date) keep the highest-value signal.
///     Rationale — a habit is as complete as its most optimistic evidence says.
///  4. Clamp every value to 0…1.
///
/// Consumers (scoring, graph, analytics) read `.signals` only and are
/// completely unaware of how those signals were produced.
@MainActor
@Observable
final class SignalNormalizer {

    // MARK: - Public state

    /// All merged, deduplicated, clamped signals.
    /// Refreshed by calling `refresh(domains:)`.
    private(set) var signals: [DomainSignal] = []

    // MARK: - Private

    private let source: any DataSource
    private let historyDays: Int

    // MARK: - Init

    init(source: any DataSource, historyDays: Int = 30) {
        self.source      = source
        self.historyDays = historyDays
    }

    // MARK: - Refresh

    /// Pulls fresh signals from the DataSource and merges with manual HabitLog signals.
    /// Call this whenever the app comes to the foreground or domain structure changes.
    func refresh(domains: [Domain]) async {
        let sourceSignals = await source.signals(for: domains, days: historyDays)
        let manual        = DomainSignal.fromLogs(domains: domains, days: historyDays)
        signals           = Self.merge(sourceSignals + manual)
    }

    // MARK: - Convenience queries

    /// All signals whose date falls on `date` (any time of day).
    func signals(on date: Date) -> [DomainSignal] {
        let cal = Calendar.current
        return signals.filter { cal.isDate($0.date, inSameDayAs: date) }
    }

    /// Highest-value signal for a specific (domain, habit, date) triple.
    func signal(domainID: String, habitID: String, on date: Date) -> DomainSignal? {
        signals(on: date)
            .filter { $0.domainID == domainID && $0.habitID == habitID }
            .max { $0.value < $1.value }
    }

    // MARK: - Merge (internal — exposed for unit tests)

    /// Combines signals from multiple sources.
    /// For the same (domainID, habitID, calendar-day) key, keeps the highest value.
    /// Clamps all values to 0…1 as a safety net.
    static func merge(_ incoming: [DomainSignal]) -> [DomainSignal] {
        let cal = Calendar.current
        var best: [String: DomainSignal] = [:]

        for s in incoming {
            let day = cal.startOfDay(for: s.date)
            let key = "\(s.domainID)|\(s.habitID ?? "")|\(Int(day.timeIntervalSinceReferenceDate))"

            if let existing = best[key] {
                if s.value > existing.value { best[key] = s }
            } else {
                best[key] = s
            }
        }

        // Re-clamp (belt-and-suspenders; DomainSignal.init already clamps at creation)
        return best.values.map { s in
            s.value == min(1, max(0, s.value)) ? s :
            DomainSignal(domainID: s.domainID, habitID: s.habitID,
                         value: s.value, date: s.date, source: s.source)
        }
    }
}
