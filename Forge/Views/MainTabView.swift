import SwiftUI
import SwiftData

struct MainTabView: View {
    let identity: Identity
    @Environment(\.modelContext)    private var context
    @Environment(\.scenePhase)      private var scenePhase
    @Environment(SignalNormalizer.self) private var normalizer

    @State private var selectedTab = 0

    private var report: AnalyticsReport {
        AnalyticsEngine.compute(identity: identity, context: context)
    }
    private var nudges: [Nudge] {
        let isRest = DayState.find(for: .now, in: context)?.isRestDay ?? false
        return NudgeEngine.generate(from: report, isRestDay: isRest)
    }
    private var todayScore: DailyScore {
        let isRest = DayState.find(for: .now, in: context)?.isRestDay ?? false
        return computeScore(domains: identity.domains, date: .now, isRestDay: isRest)
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            TodayView(identity: identity, nudges: nudges)
                .tabItem { Label("Today",     systemImage: "circle.hexagongrid.fill") }
                .tag(0)

            IdentityGraphView(
                identity: identity,
                report:   report,
                signals:  normalizer.signals,
                nudges:   nudges
            )
            .tabItem { Label("Graph",     systemImage: "point.3.connected.trianglepath.dotted") }
            .tag(1)

            AnalyticsView(identity: identity, report: report, nudges: nudges)
                .tabItem { Label("Analytics", systemImage: "chart.xyaxis.line") }
                .tag(2)

            IdentityTabView(identity: identity)
                .tabItem { Label("Identity",  systemImage: "person.fill") }
                .tag(3)
        }
        .tint(.white)
        .task { await refreshAll() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await refreshAll() } }
        }
        // Push score to watch whenever it changes
        .onChange(of: todayScore.total) { _, _ in
            WatchSender.shared.send(identity: identity, score: todayScore)
        }
    }

    private func refreshAll() async {
        await normalizer.refresh(domains: identity.domains)
        WatchSender.shared.send(identity: identity, score: todayScore)
    }
}
