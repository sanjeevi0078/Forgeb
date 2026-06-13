import Foundation
import Observation

/// Stub for real HealthKit integration.
///
/// To activate:
///   1. Change the typealias in HealthDataProvider.swift to `LiveHealthProvider`
///   2. Add HealthKit capability in Xcode Signing & Capabilities
///   3. Implement each method using HKHealthStore queries (see HealthKitManager.swift for reference)
@MainActor
@Observable
final class LiveHealthProvider: HealthDataProvider {

    private(set) var cachedSteps: Int = 0
    private(set) var cachedSleepHours: Double = 0
    private(set) var cachedWorkoutMinutes: Int = 0
    private(set) var cachedHeartRate: Int? = nil

    func refresh() async {
        // TODO: query HKHealthStore — see HealthKitManager.swift for patterns
    }

    func history(days: Int) async -> [DailyHealthRecord] {
        // TODO: query HealthKit for trailing N-day records
        return []
    }
}
