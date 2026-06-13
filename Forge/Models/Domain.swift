import Foundation
import SwiftData

@Model
final class Domain {
    var name: String
    var colorHex: String
    var weight: Int
    @Relationship(deleteRule: .cascade) var habits: [Habit]

    init(name: String, colorHex: String, weight: Int) {
        self.name = name
        self.colorHex = colorHex
        self.weight = weight
        self.habits = []
    }
}
