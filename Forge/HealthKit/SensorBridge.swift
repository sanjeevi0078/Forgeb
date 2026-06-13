import Foundation
import SwiftData

/// Writes HabitLog entries for sensor-backed habits from the current provider readings.
/// Add-only: never removes logs (preserves manual overrides and past completions).
/// Call on the main actor after every health provider refresh.
@MainActor
enum SensorBridge {

    static func sync(domains: [Domain], health: ActiveHealthProvider, context: ModelContext) {
        let today = Date.now
        var dirty = false

        for domain in domains {
            for habit in domain.habits {
                guard let key = habit.sensorKey      else { continue }
                guard !habit.isComplete(on: today)   else { continue }
                guard shouldComplete(key: key, health: health) else { continue }

                let log = HabitLog()
                habit.logs.append(log)
                context.insert(log)
                dirty = true
            }
        }

        if dirty { try? context.save() }
    }

    private static func shouldComplete(key: String, health: ActiveHealthProvider) -> Bool {
        switch key {
        case "workout": return health.cachedWorkoutMinutes > 0
        case "sleep":   return health.cachedSleepHours >= 6.0
        case "steps":   return health.cachedSteps >= 10_000
        default:        return false
        }
    }
}
