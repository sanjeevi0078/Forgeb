import Foundation
import Observation

/// Real HealthKit provider. Wraps HealthKitManager for foreground reads.
/// On simulator (HealthKit unavailable), HealthKitManager falls back to built-in mock values.
/// No background delivery — foreground read on scene-active is sufficient.
@MainActor
@Observable
final class LiveHealthProvider: HealthDataProvider {

    private let manager = HealthKitManager()

    private(set) var cachedSteps: Int = 0
    private(set) var cachedSleepHours: Double = 0
    private(set) var cachedWorkoutMinutes: Int = 0
    private(set) var cachedHeartRate: Int? = nil

    func refresh() async {
        // requestAuthorizationAndRefresh() is idempotent — shows prompt once, then just refreshes.
        await manager.requestAuthorizationAndRefresh()
        cachedSteps          = manager.todaySteps
        cachedSleepHours     = manager.lastNightSleepHours
        cachedWorkoutMinutes = manager.todayWorkouts.reduce(0) { $0 + $1.durationMinutes }
        cachedHeartRate      = manager.latestHeartRate
    }

    func history(days: Int) async -> [DailyHealthRecord] {
        // History is not used by any live code path (DemoDataLoader uses MockHealthProvider directly).
        return []
    }
}
