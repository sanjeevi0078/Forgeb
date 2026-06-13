import Foundation

/// Deterministic, realistic signals for ~30 days.
///
/// Design goals:
///  - Any (domainID, habitID, date) triple always produces the same value across runs.
///  - Values look like real human behaviour: sensor habits partial, manual habits ~72% binary.
///  - Works for any domain structure — not hardcoded to the default template.
///
/// Algorithm: splitmix64-style hash of (habit composite key, calendar day ordinal).
@MainActor
final class MockDataSource: DataSource {

    func signals(for domains: [Domain], days: Int) async -> [DomainSignal] {
        var result: [DomainSignal] = []
        let cal   = Calendar.current
        let today = Date.now

        for offset in 0..<days {
            guard let date = cal.date(byAdding: .day, value: -offset, to: today) else { continue }
            let dayOrd = cal.ordinality(of: .day, in: .era, for: date) ?? 0

            for domain in domains {
                for habit in domain.habits {
                    // Manual habits (no sensorKey) come from HabitLogs, not mock signals.
                    // Generating signals here too would override the seeded per-domain rates
                    // via SignalNormalizer.merge's max-wins rule.
                    guard habit.sensorKey != nil else { continue }
                    let v = value(domain: domain.name, habit: habit.name, dayOrd: dayOrd)
                    guard v > 0.001 else { continue }
                    result.append(DomainSignal(
                        domainID: domain.name,
                        habitID:  habit.name,
                        value:    v,
                        date:     date,
                        source:   .mockData
                    ))
                }
            }
        }
        return result
    }

    // MARK: - Value generation

    /// Returns a normalized 0…1 value for a habit on a given calendar day.
    /// Sensor-mapped habits get continuous values; manual habits are ~72%-binary.
    func value(domain: String, habit: String, dayOrd: Int) -> Double {
        let compositeKey = "\(domain)|\(habit)".hashValue
        let r1 = hash(compositeKey, dayOrd)
        let r2 = hash(compositeKey &+ 1, dayOrd)
        let bell = (r1 + r2) / 2.0   // approximates a bell-curve centre

        // Sensor-flavoured habits: produce continuous partial values
        let lower = habit.lowercased()
        if lower.contains("sleep") || lower.contains("8 hours") {
            // 5.5–8.5 h / 8 h goal → 0.69–1.0
            return min(1.0, (5.5 + bell * 3.0) / 8.0)
        }
        if lower.contains("steps") || lower.contains("walk") || lower.contains("10k") {
            // 3 000–12 000 / 10 000 goal
            return min(1.0, (3_000.0 + r1 * 9_000.0) / 10_000.0)
        }
        if lower.contains("workout") || lower.contains("work out") || lower.contains("30+") {
            // ~57 % days have a workout; 20–70 min / 30 min goal
            guard r1 < 0.57 else { return 0 }
            return min(1.0, (20.0 + r2 * 50.0) / 30.0)
        }
        if lower.contains("heart") || lower.contains("hr") {
            return 1.0  // always present when it exists
        }

        // Default: binary with ~72 % completion rate
        return r1 < 0.72 ? 1.0 : 0.0
    }

    // MARK: - Deterministic hash (splitmix64 variant)

    /// Stable across app launches; different for every (a, b) pair.
    private func hash(_ a: Int, _ b: Int) -> Double {
        var x = UInt64(bitPattern: Int64(a &* 6_364_136_223_846_793_005
                                       &+ b &* 1_442_695_040_888_963_407))
        x ^= x >> 33; x = x &* 0xff51afd7ed558ccd
        x ^= x >> 33; x = x &* 0xc4ceb9fe1a85ec53
        x ^= x >> 33
        return Double(x) / Double(UInt64.max)
    }
}
