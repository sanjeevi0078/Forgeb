import Foundation
import HealthKit

// Lightweight value type used throughout the app — no HealthKit import needed at call sites.
struct WorkoutSummary: Identifiable, Sendable {
    let id: UUID
    let type: String
    let durationMinutes: Int
    let date: Date
}

@MainActor
@Observable
final class HealthKitManager {

    // MARK: - Published state

    private(set) var todaySteps: Int = 0
    private(set) var lastNightSleepHours: Double = 0
    private(set) var todayWorkouts: [WorkoutSummary] = []
    private(set) var latestHeartRate: Int? = nil
    private(set) var isAuthorized = false
    private(set) var isDenied = false

    let isAvailable: Bool = HKHealthStore.isHealthDataAvailable()

    // MARK: - Private

    private let store = HKHealthStore()

    private let readTypes: Set<HKObjectType> = [
        HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!,
        HKObjectType.workoutType(),
        HKQuantityType(.stepCount),
        HKQuantityType(.heartRate),
    ]

    // MARK: - Public API

    /// Call on first Today-screen appear. Shows auth prompt if not yet decided, then refreshes.
    func requestAuthorizationAndRefresh() async {
        guard isAvailable else { loadMockData(); return }
        do {
            try await store.requestAuthorization(toShare: [], read: readTypes)
            isAuthorized = true
            await refresh()
        } catch {
            isDenied = true
        }
    }

    /// Foreground pull — call whenever Today screen becomes active.
    func refresh() async {
        guard isAvailable else { loadMockData(); return }
        todaySteps          = await fetchTodaySteps()
        lastNightSleepHours = await fetchLastNightSleep()
        todayWorkouts       = await fetchTodayWorkouts()
        latestHeartRate     = await fetchLatestHeartRate()
    }

    // MARK: - Simulator / HealthKit-unavailable mock

    private func loadMockData() {
        todaySteps          = 7_843
        lastNightSleepHours = 7.2
        latestHeartRate     = 68
        todayWorkouts       = [WorkoutSummary(id: UUID(), type: "Running", durationMinutes: 35, date: .now)]
    }

    // MARK: - Fetch: Steps

    private func fetchTodaySteps() async -> Int {
        let start = Calendar.current.startOfDay(for: .now)
        let pred  = HKQuery.predicateForSamples(withStart: start, end: .now, options: .strictStartDate)
        let store = self.store
        return await withCheckedContinuation { cont in
            let q = HKStatisticsQuery(
                quantityType: HKQuantityType(.stepCount),
                quantitySamplePredicate: pred,
                options: .cumulativeSum
            ) { _, result, _ in
                let n = result?.sumQuantity()?.doubleValue(for: .count()) ?? 0
                cont.resume(returning: Int(n))
            }
            store.execute(q)
        }
    }

    // MARK: - Fetch: Sleep

    private func fetchLastNightSleep() async -> Double {
        let cal      = Calendar.current
        let noon     = cal.date(bySettingHour: 12, minute: 0, second: 0, of: .now)!
        let start    = noon.addingTimeInterval(-86_400)   // 24-h window ending at noon today
        let pred     = HKQuery.predicateForSamples(withStart: start, end: noon, options: .strictStartDate)
        let sortDesc = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        let store    = self.store
        return await withCheckedContinuation { cont in
            let q = HKSampleQuery(
                sampleType: HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!,
                predicate: pred,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [sortDesc]
            ) { _, samples, _ in
                let secs = (samples as? [HKCategorySample] ?? [])
                    .filter { Self.isAsleepValue($0.value) }
                    .reduce(0.0) { $0 + $1.endDate.timeIntervalSince($1.startDate) }
                cont.resume(returning: secs / 3600)
            }
            store.execute(q)
        }
    }

    // MARK: - Fetch: Workouts (today only)

    private func fetchTodayWorkouts() async -> [WorkoutSummary] {
        let start    = Calendar.current.startOfDay(for: .now)
        let pred     = HKQuery.predicateForSamples(withStart: start, end: .now, options: .strictStartDate)
        let sortDesc = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        let store    = self.store
        return await withCheckedContinuation { cont in
            let q = HKSampleQuery(
                sampleType: HKObjectType.workoutType(),
                predicate: pred,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [sortDesc]
            ) { _, samples, _ in
                let list = (samples as? [HKWorkout] ?? []).map {
                    WorkoutSummary(
                        id: $0.uuid,
                        type: $0.workoutActivityType.displayName,
                        durationMinutes: Int($0.duration / 60),
                        date: $0.endDate
                    )
                }
                cont.resume(returning: list)
            }
            store.execute(q)
        }
    }

    // MARK: - Fetch: Heart Rate (latest sample)

    private func fetchLatestHeartRate() async -> Int? {
        let sortDesc = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        let store    = self.store
        return await withCheckedContinuation { cont in
            let q = HKSampleQuery(
                sampleType: HKQuantityType(.heartRate),
                predicate: nil,
                limit: 1,
                sortDescriptors: [sortDesc]
            ) { _, samples, _ in
                guard let s = samples?.first as? HKQuantitySample else {
                    cont.resume(returning: nil); return
                }
                cont.resume(returning: Int(s.quantity.doubleValue(for: HKUnit(from: "count/min"))))
            }
            store.execute(q)
        }
    }

    // MARK: - Helpers

    private nonisolated static func isAsleepValue(_ v: Int) -> Bool {
        let stages: Set<Int> = [
            HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
            HKCategoryValueSleepAnalysis.asleepCore.rawValue,
            HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
            HKCategoryValueSleepAnalysis.asleepREM.rawValue,
        ]
        return stages.contains(v)
    }
}

private extension HKWorkoutActivityType {
    var displayName: String {
        switch self {
        case .running:                          return "Running"
        case .walking:                          return "Walking"
        case .cycling:                          return "Cycling"
        case .swimming:                         return "Swimming"
        case .yoga:                             return "Yoga"
        case .traditionalStrengthTraining:      return "Strength"
        case .functionalStrengthTraining:       return "Functional Strength"
        case .highIntensityIntervalTraining:    return "HIIT"
        case .elliptical:                       return "Elliptical"
        case .rowing:                           return "Rowing"
        default:                                return "Workout"
        }
    }
}
