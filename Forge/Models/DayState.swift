import Foundation
import SwiftData

@Model
final class DayState {
    var date: Date
    var isRestDay: Bool

    init(date: Date, isRestDay: Bool = false) {
        self.date = date
        self.isRestDay = isRestDay
    }

    static func find(for date: Date, in context: ModelContext) -> DayState? {
        let cal = Calendar.current
        let start = cal.startOfDay(for: date)
        guard let end = cal.date(byAdding: .day, value: 1, to: start) else { return nil }
        let descriptor = FetchDescriptor<DayState>(
            predicate: #Predicate { $0.date >= start && $0.date < end }
        )
        return (try? context.fetch(descriptor))?.first
    }
}
