import Foundation

// MARK: - Signal source

/// Where a signal originated.
/// Scoring, graph, and analytics are 100% ignorant of this field — they read `value` only.
/// `source` is metadata for debugging, analytics breakdowns, and future AI context.
enum SignalSource: String, Sendable, Hashable {
    case manualCheckIn      // User tapped the habit circle
    case bookProgress       // Pages advanced via the Book activity
    case leetCodeProgress   // Problems solved via LeetCode activity
    case mockData           // MockDataSource — deterministic fake data
    case liveSensor         // Real HealthKit via LiveSensorDataSource (future)
}

// MARK: - Canonical signal type

/// The single data unit flowing through the entire pipeline.
///
/// Every upstream source — manual taps, book progress, mock data, live HealthKit —
/// normalises its output into this type before anything downstream consumes it.
/// Scoring, graph, and analytics read DomainSignals ONLY; they are source-agnostic.
struct DomainSignal: Identifiable, Sendable {
    let id: UUID
    let domainID: String    // matches Domain.name (the stable identifier)
    let habitID: String?    // matches Habit.name within that domain; nil = domain-level signal
    let value: Double       // 0…1  (1 = fully complete, 0 = no contribution)
    let date: Date
    let source: SignalSource

    /// Designated init — always clamps value to 0…1 so consumers never see out-of-range data.
    init(
        domainID: String,
        habitID: String? = nil,
        value: Double,
        date: Date,
        source: SignalSource
    ) {
        self.id       = UUID()
        self.domainID = domainID
        self.habitID  = habitID
        self.value    = min(1, max(0, value))
        self.date     = date
        self.source   = source
    }
}

// MARK: - HabitLog → DomainSignal conversion

extension DomainSignal {
    /// Reads SwiftData HabitLog relationships and converts to DomainSignals.
    /// Used by SignalNormalizer to merge manual check-offs with DataSource signals.
    static func fromLogs(domains: [Domain], days: Int = 30) -> [DomainSignal] {
        let cal   = Calendar.current
        let today = Date.now
        var result: [DomainSignal] = []

        for domain in domains {
            for habit in domain.habits {
                for offset in 0..<days {
                    guard let date = cal.date(byAdding: .day, value: -offset, to: today) else { continue }
                    guard habit.isComplete(on: date) else { continue }
                    result.append(DomainSignal(
                        domainID: domain.name,
                        habitID:  habit.name,
                        value:    1.0,
                        date:     date,
                        source:   .manualCheckIn
                    ))
                }

                // Continuous book-progress signal for today
                if let book = habit.book, book.totalPages > 0 {
                    result.append(DomainSignal(
                        domainID: domain.name,
                        habitID:  habit.name,
                        value:    book.activityProgress,
                        date:     today,
                        source:   .bookProgress
                    ))
                }
            }
        }
        return result
    }
}
