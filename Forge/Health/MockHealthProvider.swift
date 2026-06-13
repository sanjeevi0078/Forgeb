import Foundation
import Observation

/// Deterministic mock health data.
/// All values are computed from the calendar day ordinal, so the data is:
///   - Stable across app launches (same day → same numbers)
///   - Different across days (realistic variation)
///   - Trend-shaped: sleep ~7h avg, steps ~7k avg, workouts ~4/week
@MainActor
@Observable
final class MockHealthProvider: HealthDataProvider {

    // MARK: - Cached values (observed by SwiftUI views)

    private(set) var cachedSteps: Int = 0
    private(set) var cachedSleepHours: Double = 0
    private(set) var cachedWorkoutMinutes: Int = 0
    private(set) var cachedHeartRate: Int? = nil

    // MARK: - HealthDataProvider

    func refresh() async {
        let today = Date.now
        cachedSteps          = steps(for: today)
        cachedSleepHours     = sleep(for: today)
        cachedWorkoutMinutes = workout(for: today)
        cachedHeartRate      = hr(for: today)
    }

    func history(days: Int) async -> [DailyHealthRecord] {
        synchronousHistory(days: days)
    }

    // MARK: - Synchronous history (used by Seeder — no async needed)

    func synchronousHistory(days: Int) -> [DailyHealthRecord] {
        let cal = Calendar.current
        let today = Date.now
        return (0..<days).compactMap { offset in
            guard let date = cal.date(byAdding: .day, value: -offset, to: today) else { return nil }
            return DailyHealthRecord(
                date: date,
                steps: steps(for: date),
                sleepHours: sleep(for: date),
                workoutMinutes: workout(for: date),
                heartRate: hr(for: date)
            )
        }
    }

    // MARK: - Generators

    private func steps(for date: Date) -> Int {
        // 3 000 – 12 000, centred around 7 000
        let r = pseudo(date, offset: 0)
        let base = 3_000 + r * 9_000
        // Occasional high-step day
        return Int(pseudo(date, offset: 10) > 0.85 ? base * 1.4 : base)
    }

    private func sleep(for date: Date) -> Double {
        // 5.5 – 8.5 h, biased toward 7–8 h
        let r = pseudo(date, offset: 1)
        // bell-curve approximation using two uniforms
        let bell = (r + pseudo(date, offset: 11)) / 2
        return 5.5 + bell * 3.0
    }

    private func workout(for date: Date) -> Int {
        // ~57% of days have a workout (≈4 per week)
        guard pseudo(date, offset: 2) < 0.57 else { return 0 }
        return Int(20 + pseudo(date, offset: 3) * 50)  // 20–70 min
    }

    private func hr(for date: Date) -> Int {
        Int(58 + pseudo(date, offset: 4) * 30)  // 58–88 bpm
    }

    // MARK: - Deterministic pseudo-random (splitmix64 variant)
    // Same (date, offset) pair → same Double in [0, 1), stable across runs.

    private func pseudo(_ date: Date, offset: Int) -> Double {
        let ord = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 1
        var x = UInt64(bitPattern: Int64(ord &* 6_364_136_223_846_793_005 &+ offset &* 1_442_695_040_888_963_407))
        x ^= x >> 33; x = x &* 0xff51afd7ed558ccd
        x ^= x >> 33; x = x &* 0xc4ceb9fe1a85ec53
        x ^= x >> 33
        return Double(x) / Double(UInt64.max)
    }
}
