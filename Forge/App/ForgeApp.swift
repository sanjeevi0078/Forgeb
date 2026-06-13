import SwiftUI
import SwiftData

@main
struct ForgeApp: App {
    let container: ModelContainer
    @State private var healthProvider = ActiveHealthProvider()
    @State private var normalizer     = SignalNormalizer(source: ActiveDataSource())

    init() {
        do {
            let schema = Schema([
                Identity.self, Domain.self, Habit.self,
                HabitLog.self, DayState.self, Book.self, LeetCodeTrack.self,
            ])
            container = try ModelContainer(for: schema)
        } catch {
            fatalError("ModelContainer failed: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .modelContainer(container)
                .environment(healthProvider)
                .environment(normalizer)
        }
    }
}
