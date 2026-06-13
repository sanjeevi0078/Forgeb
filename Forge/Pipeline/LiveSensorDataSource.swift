import Foundation
import HealthKit

/// Real HealthKit data source — produces N-day sensor signals for the pipeline.
/// Authorization is requested once; subsequent calls just re-query (foreground, no background delivery).
/// On simulator (HealthKit unavailable), delegates to MockDataSource so the app stays functional.
@MainActor
final class LiveSensorDataSource: DataSource {

    private let store = HKHealthStore()
    private var authorized = false

    func signals(for domains: [Domain], days: Int) async -> [DomainSignal] {
        guard HKHealthStore.isHealthDataAvailable() else {
            return await MockDataSource().signals(for: domains, days: days)
        }

        if !authorized {
            let readTypes: Set<HKObjectType> = [
                HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!,
                HKObjectType.workoutType(),
                HKQuantityType(.stepCount),
                HKQuantityType(.heartRate),
            ]
            try? await store.requestAuthorization(toShare: [], read: readTypes)
            authorized = true
        }

        let cal   = Calendar.current
        let today = cal.startOfDay(for: .now)
        guard let startDate = cal.date(byAdding: .day, value: -(days - 1), to: today) else {
            return []
        }

        // Three HealthKit queries in parallel
        async let stepsMap   = fetchDailySteps(from: startDate, to: .now)
        async let workoutMap = fetchDailyWorkoutMinutes(from: startDate, to: .now)
        async let sleepMap   = fetchDailySleepHours(from: startDate, to: .now)
        let (stepsPerDay, workoutsPerDay, sleepPerDay) = await (stepsMap, workoutMap, sleepMap)

        var result: [DomainSignal] = []

        for domain in domains {
            for habit in domain.habits {
                guard let key = habit.sensorKey else { continue }
                for offset in 0..<days {
                    guard let date = cal.date(byAdding: .day, value: -offset, to: today) else { continue }
                    let dayKey = cal.startOfDay(for: date)

                    let passed: Bool
                    switch key {
                    case "steps":   passed = (stepsPerDay[dayKey]   ?? 0)   >= 10_000
                    case "workout": passed = (workoutsPerDay[dayKey] ?? 0)   > 0
                    case "sleep":   passed = (sleepPerDay[dayKey]    ?? 0.0) >= 6.0
                    default:        passed = false
                    }

                    if passed {
                        result.append(DomainSignal(
                            domainID: domain.name,
                            habitID:  habit.name,
                            value:    1.0,
                            date:     date,
                            source:   .liveSensor
                        ))
                    }
                }
            }
        }

        return result
    }

    // MARK: - Steps (daily collection query)

    private func fetchDailySteps(from start: Date, to end: Date) async -> [Date: Int] {
        guard let stepType = HKQuantityType.quantityType(forIdentifier: .stepCount) else { return [:] }
        let cal      = Calendar.current
        let anchor   = cal.startOfDay(for: start)
        let interval = DateComponents(day: 1)
        let pred     = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        let store    = self.store

        return await withCheckedContinuation { cont in
            var result: [Date: Int] = [:]
            let q = HKStatisticsCollectionQuery(
                quantityType: stepType,
                quantitySamplePredicate: pred,
                options: .cumulativeSum,
                anchorDate: anchor,
                intervalComponents: interval
            )
            q.initialResultsHandler = { _, collection, _ in
                collection?.enumerateStatistics(from: start, to: end) { stats, _ in
                    let count = Int(stats.sumQuantity()?.doubleValue(for: .count()) ?? 0)
                    result[cal.startOfDay(for: stats.startDate)] = count
                }
                cont.resume(returning: result)
            }
            store.execute(q)
        }
    }

    // MARK: - Workouts

    private func fetchDailyWorkoutMinutes(from start: Date, to end: Date) async -> [Date: Int] {
        let pred  = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        let store = self.store
        let cal   = Calendar.current

        return await withCheckedContinuation { cont in
            var result: [Date: Int] = [:]
            let q = HKSampleQuery(
                sampleType: HKObjectType.workoutType(),
                predicate: pred,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: nil
            ) { _, samples, _ in
                for workout in (samples as? [HKWorkout] ?? []) {
                    let day = cal.startOfDay(for: workout.startDate)
                    result[day, default: 0] += Int(workout.duration / 60)
                }
                cont.resume(returning: result)
            }
            store.execute(q)
        }
    }

    // MARK: - Sleep

    private func fetchDailySleepHours(from start: Date, to end: Date) async -> [Date: Double] {
        let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!
        let pred  = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        let store = self.store
        let cal   = Calendar.current

        return await withCheckedContinuation { cont in
            var result: [Date: Double] = [:]
            let q = HKSampleQuery(
                sampleType: sleepType,
                predicate: pred,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: nil
            ) { _, samples, _ in
                for sample in (samples as? [HKCategorySample] ?? []) {
                    guard Self.isAsleepValue(sample.value) else { continue }
                    let day   = cal.startOfDay(for: sample.endDate)
                    let hours = sample.endDate.timeIntervalSince(sample.startDate) / 3600
                    result[day, default: 0.0] += hours
                }
                cont.resume(returning: result)
            }
            store.execute(q)
        }
    }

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
