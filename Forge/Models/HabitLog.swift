import Foundation
import SwiftData

@Model
final class HabitLog {
    var date: Date

    init(date: Date = .now) {
        self.date = date
    }
}
