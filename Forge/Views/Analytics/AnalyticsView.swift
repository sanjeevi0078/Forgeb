import SwiftUI
import Charts
import SwiftData

struct AnalyticsView: View {
    let identity: Identity
    let report: AnalyticsReport
    let nudges: [Nudge]

    @Environment(\.modelContext) private var context

    private let coach = ActiveCoachProvider()
    @State private var weeklyCoachMessage: CoachMessage? = nil

    private var scoreHistory: [(date: Date, score: Double, isRestDay: Bool)] {
        AnalyticsEngine.scoreHistory(identity: identity, context: context, days: 30)
    }

    private var isRestDay: Bool {
        DayState.find(for: .now, in: context)?.isRestDay ?? false
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    heroCard
                    if let msg = weeklyCoachMessage { weeklyCoachCard(msg) }
                    scoreChartCard
                    domainBarsCard
                    if !report.bookProjections.isEmpty { bookProjectionsCard }
                    nudgesCard
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 40)
            }
            .background((Color(hex: "0A0A0F") ?? .black).ignoresSafeArea())
            .navigationTitle("Analytics")
            .navigationBarTitleDisplayMode(.large)
            .task(id: report.generatedAt) {
                let facts = CoachFacts.build(
                    report: report,
                    nudges: nudges,
                    identityScore: report.identityTrend.rollingAvg7Day,
                    isRestDay: isRestDay
                )
                weeklyCoachMessage = await coach.coachMessage(from: facts)
            }
        }
    }

    // MARK: - Weekly coach read

    private func weeklyCoachCard(_ msg: CoachMessage) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color(hex: "7B61FF")!)
                Text("Weekly Read")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color(hex: "7B61FF")!.opacity(0.80))
                    .tracking(0.8)
            }
            Text(msg.headline)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white.opacity(0.92))
            Text(msg.body)
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.55))
                .fixedSize(horizontal: false, vertical: true)
            if let action = msg.suggestedAction {
                Text(action)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color(hex: "7B61FF")!.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: "7B61FF")!.opacity(0.07))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color(hex: "7B61FF")!.opacity(0.18), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    // MARK: - Hero: 7-day score + WoW change

    private var heroCard: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text("7-Day Average")
                    .font(.caption.uppercaseSmallCaps())
                    .foregroundStyle(.white.opacity(0.4))
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(String(format: "%.0f", report.identityTrend.rollingAvg7Day))
                        .font(.system(size: 52, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("/ 100")
                        .font(.callout)
                        .foregroundStyle(.white.opacity(0.35))
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 8) {
                wowBadge
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Prior week")
                        .font(.caption2).foregroundStyle(.white.opacity(0.35))
                    Text(String(format: "%.0f", report.identityTrend.priorAvg7Day))
                        .font(.subheadline.bold().monospacedDigit())
                        .foregroundStyle(.white.opacity(0.5))
                }
            }
        }
        .padding(20)
        .background {
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(hex: "7B61FF")!.opacity(0.10))
                .overlay(RoundedRectangle(cornerRadius: 20)
                    .stroke(Color(hex: "7B61FF")!.opacity(0.18), lineWidth: 1))
        }
    }

    private var wowBadge: some View {
        let change = report.identityTrend.weekOverWeekChange
        let isUp   = change >= 0
        return HStack(spacing: 4) {
            Image(systemName: isUp ? "arrow.up.right" : "arrow.down.right")
                .font(.caption2.bold())
            Text(String(format: "%+.0f%%", change))
                .font(.caption.bold().monospacedDigit())
        }
        .foregroundStyle(isUp ? .green : .red)
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background((isUp ? Color.green : Color.red).opacity(0.12))
        .clipShape(Capsule())
    }

    // MARK: - Identity score line chart

    private var scoreChartCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel("Score History · 30 days")

            let active = scoreHistory.filter { !$0.isRestDay }

            Chart {
                ForEach(active, id: \.date) { pt in
                    AreaMark(
                        x: .value("Date", pt.date, unit: .day),
                        y: .value("Score", pt.score)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [(Color(hex: "7B61FF") ?? .purple).opacity(0.3), .clear],
                            startPoint: .top, endPoint: .bottom
                        )
                    )

                    LineMark(
                        x: .value("Date", pt.date, unit: .day),
                        y: .value("Score", pt.score)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(Color(hex: "7B61FF") ?? .purple)
                    .lineStyle(StrokeStyle(lineWidth: 1.8))
                }
            }
            .chartYScale(domain: 0...100)
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: 7)) {
                    AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                        .foregroundStyle(.white.opacity(0.35))
                    AxisGridLine().foregroundStyle(.white.opacity(0.05))
                }
            }
            .chartYAxis {
                AxisMarks(values: [0, 50, 100]) {
                    AxisGridLine().foregroundStyle(.white.opacity(0.05))
                    AxisValueLabel().foregroundStyle(.white.opacity(0.35))
                }
            }
            .frame(height: 140)
        }
        .card()
    }

    // MARK: - Domain bars

    private var domainBarsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel("Domains · This week")

            Chart {
                ForEach(report.domainTrends) { trend in
                    BarMark(
                        x: .value("Score", trend.currentWeekAvg),
                        y: .value("Domain", trend.domainName)
                    )
                    .foregroundStyle(Color(hex: trend.colorHex) ?? .gray)
                    .cornerRadius(4)
                    .annotation(position: .trailing, alignment: .leading) {
                        let sign = trend.percentChange >= 0 ? "+" : ""
                        Text("\(sign)\(Int(trend.percentChange))%")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(
                                trend.direction == .up   ? Color.green :
                                trend.direction == .down ? Color.red   : Color.white.opacity(0.35)
                            )
                    }
                }
            }
            .chartXScale(domain: 0...100)
            .chartXAxis {
                AxisMarks(values: [0, 25, 50, 75, 100]) {
                    AxisGridLine().foregroundStyle(.white.opacity(0.05))
                    AxisValueLabel().foregroundStyle(.white.opacity(0.35))
                }
            }
            .chartYAxis {
                AxisMarks { AxisValueLabel().foregroundStyle(.white.opacity(0.65)) }
            }
            .chartLegend(.hidden)
            .frame(height: CGFloat(report.domainTrends.count * 44 + 16))
        }
        .card()
    }

    // MARK: - Book projections

    private var bookProjectionsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel("Reading Projections")

            ForEach(report.bookProjections) { proj in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(proj.bookTitle).font(.subheadline.bold()).foregroundStyle(.white)
                        Spacer()
                        Text("~\(proj.daysToFinish) days")
                            .font(.caption.bold())
                            .foregroundStyle(Color(hex: "FF9F0A") ?? .orange)
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(.white.opacity(0.07)).frame(height: 5)
                            Capsule()
                                .fill(Color(hex: "FF9F0A") ?? .orange)
                                .frame(
                                    width: geo.size.width * CGFloat(proj.currentPage) / CGFloat(max(proj.totalPages, 1)),
                                    height: 5
                                )
                        }
                    }
                    .frame(height: 5)

                    HStack {
                        Text("pg \(proj.currentPage) / \(proj.totalPages)")
                            .font(.caption2).foregroundStyle(.white.opacity(0.38))
                        Spacer()
                        Text(String(format: "%.1f pg/day", proj.effectivePagesPerDay))
                            .font(.caption2).foregroundStyle(.white.opacity(0.38))
                    }
                }
                .padding(12)
                .background(.white.opacity(0.04))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
        .card()
    }

    // MARK: - Nudges

    private var nudgesCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel("Insights")

            if nudges.isEmpty {
                HStack {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    Text("Nothing to flag — keep it up.")
                        .font(.subheadline).foregroundStyle(.white.opacity(0.5))
                }
                .padding(.vertical, 6)
            } else {
                ForEach(nudges) { nudge in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: nudge.kind.systemImage)
                            .font(.system(size: 15))
                            .foregroundStyle(nudge.kind.color)
                            .frame(width: 22)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(nudge.headline).font(.subheadline.bold()).foregroundStyle(.white)
                            Text(nudge.body).font(.caption).foregroundStyle(.white.opacity(0.5))
                        }
                    }
                    .padding(12)
                    .background(nudge.kind.color.opacity(0.07))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
        }
        .card()
    }

    // MARK: - Helpers

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.bold())
            .foregroundStyle(.white.opacity(0.7))
    }
}

// MARK: - Card modifier

private extension View {
    func card() -> some View {
        self.padding(16)
            .background(.white.opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}
