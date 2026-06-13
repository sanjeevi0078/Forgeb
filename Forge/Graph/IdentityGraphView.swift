import SwiftUI
import Grape

struct IdentityGraphView: View {
    let identity: Identity
    let report: AnalyticsReport
    let signals: [DomainSignal]
    let nudges: [Nudge]

    @State private var graphState   = ForceDirectedGraphState()
    @State private var selectedNode: GraphNode?
    @State private var showList     = false
    @State private var showLegend   = true

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottomLeading) {
                (Color(hex: "0A0A0F") ?? .black).ignoresSafeArea()

                if showList {
                    IdentityListView(identity: identity, report: report, signals: signals)
                        .transition(.opacity)
                } else {
                    GraphCanvas(
                        identity: identity,
                        report: report,
                        signals: signals,
                        graphState: graphState,
                        onTap: { selectedNode = $0 }
                    )
                    .transition(.opacity)
                }

                if !showList && showLegend {
                    legend
                        .padding(16)
                        .transition(.opacity)
                }
            }
            .navigationTitle("Identity Graph")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 14) {
                        Button {
                            withAnimation { showLegend.toggle() }
                        } label: {
                            Image(systemName: "info.circle")
                                .foregroundStyle(showLegend ? .white : .white.opacity(0.4))
                        }
                        Button {
                            withAnimation(.easeInOut(duration: 0.25)) { showList.toggle() }
                        } label: {
                            Image(systemName: showList ? "circle.hexagongrid.fill" : "list.bullet")
                                .foregroundStyle(.white)
                        }
                    }
                }
            }
        }
        .sheet(item: $selectedNode) { node in
            GraphNodeDetailView(node: node, report: report, nudges: nudges)
        }
    }

    // MARK: - Legend

    private var legend: some View {
        VStack(alignment: .leading, spacing: 7) {
            legendRow("Size",       "Contribution to identity score")
            legendRow("Brightness", "7-day consistency")
            legendRow("Line weight","Pathway flow strength")
            legendRow("Dashed",     "Needs attention (< 25% flow)")
        }
        .padding(10)
        .background(.black.opacity(0.65))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func legendRow(_ key: String, _ value: String) -> some View {
        HStack(spacing: 6) {
            Text(key).font(.caption2.bold()).foregroundStyle(.white.opacity(0.6))
                .frame(width: 70, alignment: .leading)
            Text("=").font(.caption2).foregroundStyle(.white.opacity(0.3))
            Text(value).font(.caption2).foregroundStyle(.white.opacity(0.45))
        }
    }
}

// MARK: - Graph canvas

/// Separated into its own view so the type-checker handles a smaller expression.
struct GraphCanvas: View {
    let identity: Identity
    let report: AnalyticsReport
    let signals: [DomainSignal]
    let graphState: ForceDirectedGraphState
    let onTap: (GraphNode) -> Void

    var body: some View {
        let data        = buildGraph(identity: identity, signals: signals, report: report)
        let nodes       = data.nodes
        let edges       = data.edges

        // Tier y-targets (used by the position force for hierarchical layout)
        let yTargets: [String: Double] = nodes.reduce(into: [:]) { dict, n in dict[n.id] = n.tier }

        // Split by tier for per-tier annotation control
        let rootNodes   = nodes.filter { if case .identity = $0.kind { return true }; return false }
        let domainNodes = nodes.filter { if case .domain   = $0.kind { return true }; return false }
        let leafNodes   = nodes.filter {
            if case .identity = $0.kind { return false }
            if case .domain   = $0.kind { return false }
            return true
        }

        return ForceDirectedGraph(states: graphState) {

            // Edges — rendered first (behind nodes)
            Series(edges) { edge in
                LinkMark(from: edge.source, to: edge.target)
                    .foregroundStyle(.white.opacity(edge.alpha))
                    .stroke(
                        .white.opacity(edge.alpha),
                        StrokeStyle(
                            lineWidth: edge.lineWidth,
                            dash: edge.isDashed ? [5, 5] : []
                        )
                    )
            }

            // Identity root — largest, always labelled
            Series(rootNodes) { node in
                NodeMark(id: node.id)
                    .foregroundStyle(node.color.opacity(node.opacity))
                    .symbolSize(radius: node.radius)
                    .annotation(node.label, alignment: .bottom, offset: CGVector(dx: 0, dy: 6))
                    .stroke(.white.opacity(0.25), StrokeStyle(lineWidth: 1.5))
            }

            // Domain nodes — labelled
            Series(domainNodes) { node in
                NodeMark(id: node.id)
                    .foregroundStyle(node.color.opacity(node.opacity))
                    .symbolSize(radius: node.radius)
                    .annotation(node.label, alignment: .bottom, offset: CGVector(dx: 0, dy: 5))
            }

            // Habit + activity nodes — no labels (keep graph clean)
            Series(leafNodes) { node in
                NodeMark(id: node.id)
                    .foregroundStyle(node.color.opacity(node.opacity))
                    .symbolSize(radius: node.radius)
            }

        } force: {
            // Hierarchy: push each tier toward its target y-coordinate
            .position(
                direction: .y,
                targetOnDirection: .varied { yTargets[$0] ?? 0 },
                strength: .constant(0.65)
            )
            .center(strength: 0.08)
            .manyBody(strength: -140)
            .link(originalLength: .constant(80))
            .collide(radius: .constant(20))
        }
        .graphOverlay { proxy in
            Color.clear
                .contentShape(Rectangle())
                .withGraphTapGesture(proxy, of: String.self) { id in
                    if let node = nodes.first(where: { $0.id == id }) { onTap(node) }
                }
                .withGraphDragGesture(proxy, of: String.self)
                .withGraphMagnifyGesture(proxy)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - List fallback

struct IdentityListView: View {
    let identity: Identity
    let report: AnalyticsReport
    let signals: [DomainSignal]

    var body: some View {
        List {
            ForEach(identity.domains, id: \.persistentModelID) { domain in
                Section {
                    ForEach(domain.habits, id: \.persistentModelID) { habit in
                        habitRow(habit, domain: domain)
                    }
                } header: { domainHeader(domain) }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color(hex: "0A0A0F") ?? .black)
        .listStyle(.insetGrouped)
    }

    private func domainHeader(_ domain: Domain) -> some View {
        let col   = Color(hex: domain.colorHex) ?? .gray
        let score = report.domainTrends.first { $0.domainName == domain.name }?.currentWeekAvg ?? 0
        let isLeak = score < 20 && domain.weight >= 10
        return HStack(spacing: 6) {
            Circle().fill(col).frame(width: 8, height: 8)
            Text(domain.name).font(.caption.bold()).foregroundStyle(col)
            if isLeak {
                Image(systemName: "exclamationmark.circle.fill")
                    .font(.caption2).foregroundStyle(.orange)
            }
            Spacer()
            Text(String(format: "%.0f%%", score)).font(.caption).foregroundStyle(.white.opacity(0.4))
        }
    }

    private func habitRow(_ habit: Habit, domain: Domain) -> some View {
        let col  = Color(hex: domain.colorHex) ?? .gray
        let cal  = Calendar.current
        let cons = Double((0..<7).filter { offset -> Bool in
            guard let d = cal.date(byAdding: .day, value: -offset, to: .now) else { return false }
            return signals.contains {
                $0.domainID == domain.name && $0.habitID == habit.name &&
                cal.isDate($0.date, inSameDayAs: d) && $0.value > 0.05
            }
        }.count) / 7.0

        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(habit.name).font(.subheadline).foregroundStyle(.white)
                Text("\(Int(cons * 7))/7 this week · \(habit.pointWeight) pts")
                    .font(.caption2).foregroundStyle(.white.opacity(0.4))
            }
            Spacer()
            // Mini consistency bar
            Capsule()
                .fill(col.opacity(0.15))
                .overlay(alignment: .leading) {
                    Capsule().fill(col.opacity(0.8 + cons * 0.2))
                        .scaleEffect(x: cons, anchor: .leading)
                }
                .frame(width: 44, height: 4)
        }
        .listRowBackground(Color.white.opacity(0.04))
    }
}
