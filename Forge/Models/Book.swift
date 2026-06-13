import Foundation
import SwiftData

@Model
final class Book: Activity {
    var title: String
    var totalPages: Int
    var currentPage: Int
    var dailyPageGoal: Int

    var activityDisplayName: String { title }
    var activityProgress: Double {
        guard totalPages > 0 else { return 0 }
        return Double(currentPage) / Double(totalPages)
    }

    func advanceProgress() {
        currentPage = min(currentPage + dailyPageGoal, totalPages)
    }

    init(title: String, totalPages: Int, currentPage: Int = 0, dailyPageGoal: Int = 30) {
        self.title = title
        self.totalPages = totalPages
        self.currentPage = currentPage
        self.dailyPageGoal = dailyPageGoal
    }
}
