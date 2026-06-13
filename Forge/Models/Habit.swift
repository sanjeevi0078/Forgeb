import Foundation
import SwiftData

@Model
final class Habit {
    var name: String
    var pointWeight: Int
    var sensorKey: String?          // "workout" | "sleep" | "steps" | nil
    @Relationship(deleteRule: .cascade) var logs: [HabitLog]
    var book: Book?
    var leetCodeTrack: LeetCodeTrack?

    init(name: String, pointWeight: Int, sensorKey: String? = nil) {
        self.name = name
        self.pointWeight = pointWeight
        self.sensorKey = sensorKey
        self.logs = []
    }

    func isComplete(on date: Date) -> Bool {
        logs.contains { Calendar.current.isDate($0.date, inSameDayAs: date) }
    }

    var activity: (any Activity)? {
        book ?? leetCodeTrack as (any Activity)?
    }
}
