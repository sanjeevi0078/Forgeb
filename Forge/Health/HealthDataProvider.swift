import Foundation

// MARK: - Shared record type

struct DailyHealthRecord: Identifiable {
    var id: Date { date }
    let date: Date
    let steps: Int
    let sleepHours: Double
    let workoutMinutes: Int
    let heartRate: Int?
}

// MARK: - Protocol

/// Abstraction over real HealthKit and mock data.
/// Views and SensorBridge use this; swap to LiveHealthProvider in ForgeApp when ready.
@MainActor
protocol HealthDataProvider: AnyObject {
    /// Cached values — updated synchronously after refresh().
    var cachedSteps: Int { get }
    var cachedSleepHours: Double { get }
    var cachedWorkoutMinutes: Int { get }
    var cachedHeartRate: Int? { get }

    /// Pull fresh data and update cached values.
    func refresh() async

    /// Deterministic history — used by analytics and seeder.
    func history(days: Int) async -> [DailyHealthRecord]
}

// MARK: - Active provider alias
// Change this one line to swap implementations throughout the app.
typealias ActiveHealthProvider = MockHealthProvider
