import SwiftUI

struct GraphNodeDetailView: View {
    let node: GraphNode
    let report: AnalyticsReport
    let nudges: [Nudge]

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    heroCard
                    if node.isLeak { leakCard }
                    relevantNudge.map { nudgeCard($0) }
                    ForEach(stats, id: \.label) { statRow($0) }
                }
                .padding(20)
            }
            .background((Color(hex: "0A0A0F") ?? .black).ignoresSafeArea())
            .navigationTitle("Node Detail")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.foregroundStyle(.white)
                }
            }
        }
    }

    // MARK: - Hero

    private var heroCard: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(node.color.opacity(node.opacity))
                    .frame(width: 46, height: 46)
                Circle()
                    .stroke(node.color.opacity(0.4), lineWidth: 1.5)
                    .frame(width: 46, height: 46)
                if node.isLeak {
                    Image(systemName: "exclamationmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.orange)
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(nodeTitle).font(.title3.bold()).foregroundStyle(.white)
                Text(nodeSubtitle).font(.caption).foregroundStyle(.white.opacity(0.5))
            }
            Spacer()
        }
        .padding(14)
        .background(.white.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - Leak warning

    private var leakCard: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 3) {
                Text("Pathway under-contributing")
                    .font(.subheadline.bold()).foregroundStyle(.white)
                Text("This node is adding weight to your identity but delivering less than 20% of its potential. One consistent week shifts this.")
                    .font(.caption).foregroundStyle(.white.opacity(0.55))
            }
        }
        .padding(12)
        .background(.orange.opacity(0.1))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(.orange.opacity(0.25), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Relevant nudge

    private var relevantNudge: Nudge? {
        // Find the most relevant nudge for this node's domain
        let domainName: String
        switch node.kind {
        case .identity:                   return nudges.first { $0.kind == .identityImproving }
        case .domain(let n, _, _, _):     domainName = n
        case .habit(_, _, _, let dn, _):  domainName = dn
        default:                          return nil
        }
        return nudges.first { nudge in
            nudge.facts["domain"] == domainName ||
            (nudge.kind == .domainDeclining && nudge.facts["domain"] == domainName)
        }
    }

    private func nudgeCard(_ nudge: Nudge) -> some View {
        HStack(spacing: 10) {
            Image(systemName: nudge.kind.systemImage)
                .font(.system(size: 14))
                .foregroundStyle(nudge.kind.color)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 3) {
                Text(nudge.headline).font(.caption.bold()).foregroundStyle(.white)
                Text(nudge.body).font(.caption2).foregroundStyle(.white.opacity(0.55))
            }
        }
        .padding(12)
        .background(nudge.kind.color.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    // MARK: - Stats

    private struct StatRow { let label: String; let value: String; let color: Color }

    private var stats: [StatRow] {
        var base: [StatRow] = [
            StatRow(label: "7-day consistency",
                    value: String(format: "%.0f%%", node.consistency7d * 100),
                    color: consistencyColor),
            StatRow(label: "Score contribution",
                    value: String(format: "%.1f pts", node.contribution),
                    color: .white),
        ]

        switch node.kind {
        case .identity:
            let t = report.identityTrend
            base += [
                StatRow(label: "7-day avg",       value: String(format: "%.0f / 100", t.rollingAvg7Day), color: .white),
                StatRow(label: "Week-over-week",   value: String(format: "%+.0f%%",   t.weekOverWeekChange),
                        color: t.weekOverWeekChange >= 0 ? .green : .red),
            ]
        case .domain(let n, let hex, let w, let score):
            let trend = report.domainTrends.first { $0.domainName == n }
            let col   = Color(hex: hex) ?? .gray
            base += [
                StatRow(label: "Domain weight",  value: "\(w)%",                                color: col),
                StatRow(label: "This week avg",  value: String(format: "%.0f%%", score),        color: col),
                StatRow(label: "Prior week avg", value: String(format: "%.0f%%", trend?.priorWeekAvg ?? 0), color: .white.opacity(0.5)),
                StatRow(label: "Trend",          value: trend.map { trendString($0.direction) } ?? "—", color: col),
            ]
        case .habit(_, let pw, _, _, _):
            base.append(StatRow(label: "Point weight", value: "\(pw) pts", color: .white.opacity(0.6)))
        case .book(let title, let prog, let left):
            let proj = report.bookProjections.first { $0.bookTitle == title }
            base += [
                StatRow(label: "Progress",   value: String(format: "%.0f%%", prog * 100), color: .orange),
                StatRow(label: "Pages left", value: "\(left)",                             color: .white.opacity(0.5)),
            ]
            if let p = proj {
                base.append(StatRow(label: "Est. finish",
                                    value: "~\(p.daysToFinish) days @ \(String(format: "%.1f", p.effectivePagesPerDay)) pg/day",
                                    color: .white.opacity(0.6)))
            }
        case .leetcode(let streak, let total):
            base += [
                StatRow(label: "Total solved", value: "\(total)",        color: .white),
                StatRow(label: "Streak",       value: "\(streak) days",  color: .yellow),
            ]
        }
        return base
    }

    private var consistencyColor: Color {
        node.consistency7d > 0.7 ? .green :
        node.consistency7d > 0.4 ? .yellow : .red
    }

    private func trendString(_ d: DomainTrend.Direction) -> String {
        switch d { case .up: return "↑ Improving"; case .down: return "↓ Declining"; case .flat: return "→ Steady" }
    }

    // MARK: - Derived labels

    private var nodeTitle: String {
        switch node.kind {
        case .identity:                  return node.label
        case .domain(let n, _, _, _):    return n
        case .habit(let n, _, _, _, _):  return n
        case .book(let t, _, _):         return t
        case .leetcode:                  return "LeetCode Track"
        }
    }

    private var nodeSubtitle: String {
        switch node.kind {
        case .identity:                          return "Root identity node"
        case .domain(_, _, let w, _):            return "Domain · \(w)% weight"
        case .habit(_, let pw, let sk, let dn, _): return "\(dn) · \(pw) pts\(sk != nil ? " · sensor" : "")"
        case .book(_, _, let left):              return "\(left) pages remaining"
        case .leetcode(let s, let t):            return "\(t) solved · \(s)-day streak"
        }
    }

    private func statRow(_ s: StatRow) -> some View {
        HStack {
            Text(s.label).font(.subheadline).foregroundStyle(.white.opacity(0.5))
            Spacer()
            Text(s.value).font(.subheadline.bold()).foregroundStyle(s.color)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(.white.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}
