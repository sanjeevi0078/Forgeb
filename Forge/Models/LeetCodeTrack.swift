import Foundation
import SwiftData

@Model
final class LeetCodeTrack: Activity {
    var totalSolved: Int
    var dailyGoal: Int
    var streak: Int

    var activityDisplayName: String { "LeetCode" }
    var activityProgress: Double {
        guard dailyGoal > 0 else { return 0 }
        return min(Double(totalSolved % max(dailyGoal, 1)) / Double(dailyGoal), 1.0)
    }

    func advanceProgress() {
        totalSolved += dailyGoal
        streak += 1
    }

    init(totalSolved: Int = 0, dailyGoal: Int = 1, streak: Int = 0) {
        self.totalSolved = totalSolved
        self.dailyGoal = dailyGoal
        self.streak = streak
    }
}
