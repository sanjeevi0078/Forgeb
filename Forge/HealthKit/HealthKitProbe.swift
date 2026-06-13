import Foundation
import HealthKit

// Milestone 0: one-shot probe that verifies each HealthKit capability and prints
// results to the Xcode console. Compiled only in DEBUG builds.
#if DEBUG

final class HealthKitProbe {
    private let store = HKHealthStore()

    private let readTypes: Set<HKObjectType> = [
        HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!,
        HKObjectType.workoutType(),
        HKQuantityType(.stepCount),
        HKQuantityType(.heartRate),
    ]

    // Entry point — call once on first launch.
    func run() async {
        guard HKHealthStore.isHealthDataAvailable() else {
            print("🏥 [M0] Health data not available (simulator — must run on device)")
            return
        }
        print("🏥 [M0] ────── Milestone 0 HealthKit probe ──────")

        // 1. Authorization
        do {
            try await store.requestAuthorization(toShare: [], read: readTypes)
            print("🏥 [M0] Authorization request completed (user may have been prompted)")
        } catch {
            print("🏥 [M0] ❌ Authorization failed: \(error.localizedDescription)")
            return
        }

        // 2 & 3. Foreground reads
        await probeStepsAndHeartRate()
        await probeSleepAndWorkouts()

        // 4. Background delivery probe
        await probeBackgroundDelivery()

        print("🏥 [M0] ────── Probe complete ──────")
    }

    // MARK: - Test 2: Steps + Heart Rate

    private func probeStepsAndHeartRate() async {
        print("🏥 [M0] — Test 2: Today's steps + latest heart rate —")

        let startOfDay = Calendar.current.startOfDay(for: .now)
        let predicate = HKQuery.predicateForSamples(withStart: startOfDay, end: .now, options: .strictStartDate)
        let store = self.store

        // Today's step count (cumulative sum)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            let q = HKStatisticsQuery(
                quantityType: HKQuantityType(.stepCount),
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, result, error in
                if let error {
                    print("🏥 [Steps] ❌ \(error.localizedDescription)")
                } else {
                    let count = result?.sumQuantity()?.doubleValue(for: .count()) ?? 0
                    print("🏥 [Steps] Today: \(Int(count)) steps")
                }
                cont.resume()
            }
            store.execute(q)
        }

        // Latest heart rate sample
        let hrSort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            let q = HKSampleQuery(
                sampleType: HKQuantityType(.heartRate),
                predicate: nil,
                limit: 1,
                sortDescriptors: [hrSort]
            ) { _, samples, error in
                if let error {
                    print("🏥 [HR] ❌ \(error.localizedDescription)")
                } else if let s = samples?.first as? HKQuantitySample {
                    let bpm = s.quantity.doubleValue(for: HKUnit(from: "count/min"))
                    print("🏥 [HR] Latest: \(Int(bpm)) bpm @ \(Self.shortDate(s.endDate))")
                } else {
                    print("🏥 [HR] No heart rate data (denied or no Watch data yet)")
                }
                cont.resume()
            }
            store.execute(q)
        }
    }

    // MARK: - Test 3: Sleep + Workouts

    private func probeSleepAndWorkouts() async {
        print("🏥 [M0] — Test 3: Last night's sleep + recent workouts —")
        let store = self.store
        let cal = Calendar.current
        let now = Date.now

        // Sleep window: yesterday noon → today noon (broad enough for any sleep schedule)
        let todayNoon = cal.date(bySettingHour: 12, minute: 0, second: 0, of: now)!
        let windowStart = cal.date(byAdding: .hour, value: -24, to: todayNoon)!
        let sleepPred = HKQuery.predicateForSamples(withStart: windowStart, end: todayNoon, options: .strictStartDate)
        let dateSort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)

        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            let q = HKSampleQuery(
                sampleType: HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!,
                predicate: sleepPred,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [dateSort]
            ) { _, samples, error in
                if let error {
                    print("🏥 [Sleep] ❌ \(error.localizedDescription)")
                } else {
                    let asleep = (samples as? [HKCategorySample] ?? []).filter {
                        Self.isAsleepValue($0.value)
                    }
                    let totalSec = asleep.reduce(0.0) { $0 + $1.endDate.timeIntervalSince($1.startDate) }
                    let hours = totalSec / 3600
                    print("🏥 [Sleep] Last night: \(String(format: "%.1f", hours))h (\(asleep.count) asleep segments)")
                    if asleep.isEmpty { print("🏥 [Sleep] (denied, no data, or Apple Watch not synced)") }
                }
                cont.resume()
            }
            store.execute(q)
        }

        // Workouts: last 7 days
        let weekAgo = cal.date(byAdding: .day, value: -7, to: now)!
        let workoutPred = HKQuery.predicateForSamples(withStart: weekAgo, end: now, options: .strictStartDate)

        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            let q = HKSampleQuery(
                sampleType: HKObjectType.workoutType(),
                predicate: workoutPred,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [dateSort]
            ) { _, samples, error in
                if let error {
                    print("🏥 [Workouts] ❌ \(error.localizedDescription)")
                } else {
                    let workouts = samples as? [HKWorkout] ?? []
                    print("🏥 [Workouts] Last 7 days: \(workouts.count) workout(s)")
                    for w in workouts.prefix(5) {
                        let mins = Int(w.duration / 60)
                        print("  → \(w.workoutActivityType.probeName) \(mins) min  \(Self.shortDate(w.endDate))")
                    }
                }
                cont.resume()
            }
            store.execute(q)
        }
    }

    // MARK: - Test 4: Background delivery

    private func probeBackgroundDelivery() async {
        print("🏥 [M0] — Test 4: Background delivery —")
        let store = self.store

        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            store.enableBackgroundDelivery(for: HKQuantityType(.stepCount), frequency: .hourly) { success, error in
                if let error {
                    let e = error as NSError
                    print("🏥 [BGDelivery] ❌ domain=\(e.domain) code=\(e.code)")
                    print("🏥 [BGDelivery]    \(e.localizedDescription)")
                    print("🏥 [BGDelivery] → FALLBACK: foreground refresh on Today screen appear")
                } else if success {
                    print("🏥 [BGDelivery] ✅ Enabled — background delivery is provisioned on this team")
                } else {
                    print("🏥 [BGDelivery] ❌ Returned false with no error")
                    print("🏥 [BGDelivery] → FALLBACK: foreground refresh on Today screen appear")
                }
                cont.resume()
            }
        }
    }

    // MARK: - Helpers

    // Matches both the pre-iOS-16 .asleep value and the watchOS-9+ stage values.
    private static func isAsleepValue(_ value: Int) -> Bool {
        let stages: Set<Int> = [
            HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
            HKCategoryValueSleepAnalysis.asleepCore.rawValue,
            HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
            HKCategoryValueSleepAnalysis.asleepREM.rawValue,
        ]
        return stages.contains(value)
    }

    private static func shortDate(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "MM/dd HH:mm"
        return f.string(from: d)
    }
}

extension HKWorkoutActivityType {
    fileprivate var probeName: String {
        switch self {
        case .running:                      return "Running"
        case .walking:                      return "Walking"
        case .cycling:                      return "Cycling"
        case .swimming:                     return "Swimming"
        case .yoga:                         return "Yoga"
        case .traditionalStrengthTraining:  return "Strength"
        case .functionalStrengthTraining:   return "Functional Strength"
        case .highIntensityIntervalTraining:return "HIIT"
        case .elliptical:                   return "Elliptical"
        case .rowing:                       return "Rowing"
        default:                            return "Workout(\(rawValue))"
        }
    }
}

#endif
