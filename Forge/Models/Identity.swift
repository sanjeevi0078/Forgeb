import Foundation
import SwiftData

@Model
final class Identity {
    var name: String
    @Relationship(deleteRule: .cascade) var domains: [Domain]

    init(name: String, domains: [Domain] = []) {
        self.name = name
        self.domains = domains
    }
}
