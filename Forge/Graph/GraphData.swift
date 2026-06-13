import SwiftUI

// MARK: - Graph node

struct GraphNode: Identifiable {
    let id: String
    let label: String

    // Visual encoding — all derived from DomainSignals, never hardcoded
    let radius: CGFloat        // SIZE      = contribution to identity score
    let color: Color
    let opacity: Double        // FILL      = 7-day consistency (1.0 = consistent, 0.3 = slipping)

    // Metadata for the detail sheet
    let contribution: Double   // 0-100, identity score contribution
    let consistency7d: Double  // 0-1
    let isLeak: Bool           // true if high-weight but low-consistency (draining the score)
    let kind: Kind

    enum Kind {
        case identity
        case domain(name: String, colorHex: String, weight: Int, score: Double)
        case habit(name: String, pointWeight: Int, sensorKey: String?,
                   domainName: String, completionRate: Double)
        case book(title: String, progress: Double, pagesLeft: Int)
        case leetcode(streak: Int, totalSolved: Int)
    }

    /// Tier drives the hierarchy position force.
    var tier: Double {
        switch kind {
        case .identity:         return -200
        case .domain:           return -70
        case .habit:            return  70
        case .book, .leetcode:  return  200
        }
    }
}

// MARK: - Graph edge

struct GraphEdge: Identifiable {
    let id: String
    let source: String
    let target: String
    let strength: Double   // 0-1  (flow strength)

    /// EDGE THICKNESS encodes flow strength.
    var lineWidth: CGFloat  { CGFloat(0.5 + strength * 4.5) }
    /// EDGE OPACITY follows the same strength.
    var alpha: Double       { 0.07 + strength * 0.48 }
    /// Dashed = a leak: this pathway is not contributing.
    var isDashed: Bool      { strength < 0.25 }
}

// MARK: - Builder

/// Converts Identity + live DomainSignals + analytics report into graph primitives.
///
/// Visual encoding contract:
///   NODE SIZE     = contribution to identity score (weight × completion × consistency)
///   NODE OPACITY  = 7-day consistency  (bright = doing it daily; faded = slipping)
///   EDGE WEIGHT   = current flow strength (thick = active; thin-dashed = attention needed)
///   LAYOUT        = enforced by y-position force: Identity → Domains → Habits → Activities
///
/// NOTE: Grape force simulation runs ~100× slower in Debug than Release.
/// Sluggishness in the simulator is a Debug artifact, not a design issue.
///
/// `date` defaults to today so existing callers are unaffected. Pass any
/// historical date to render the graph for a past snapshot — this is the
/// hook for a future time-travel day scrubber. All consistency windows are
/// relative to `date`, not hardcoded to `.now`.
@MainActor
func buildGraph(
    identity: Identity,
    signals: [DomainSignal],
    report: AnalyticsReport,
    date: Date = .now
) -> (nodes: [GraphNode], edges: [GraphEdge]) {

    var nodes: [GraphNode] = []
    var edges: [GraphEdge] = []

    let cal   = Calendar.current
    let today = date  // use the injected date, not .now

    // ── Helpers ──────────────────────────────────────────────────────────────

    /// Fraction of the last 7 days where a habit had a positive signal.
    func consistency(domainID: String, habitID: String) -> Double {
        let hits = (0..<7).filter { offset -> Bool in
            guard let d = cal.date(byAdding: .day, value: -offset, to: today) else { return false }
            return signals.contains {
                $0.domainID == domainID &&
                $0.habitID  == habitID &&
                cal.isDate($0.date, inSameDayAs: d) &&
                $0.value > 0.05
            }
        }.count
        return Double(hits) / 7.0
    }

    // ── Identity root ─────────────────────────────────────────────────────────

    let idScore = report.identityTrend.rollingAvg7Day
    nodes.append(GraphNode(
        id:            "identity",
        label:         identity.name,
        radius:        CGFloat(28 + idScore / 100 * 16),  // 28-44
        color:         .white,
        opacity:       0.6 + idScore / 100 * 0.4,
        contribution:  idScore,
        consistency7d: idScore / 100,
        isLeak:        false,
        kind:          .identity
    ))

    // ── Domains ───────────────────────────────────────────────────────────────

    for domain in identity.domains {
        let domainID    = "domain_\(domain.name)"
        let col         = Color(hex: domain.colorHex) ?? .gray
        let trend       = report.domainTrends.first { $0.domainName == domain.name }
        let domScore    = trend?.currentWeekAvg ?? 0

        // Consistency = average of all habits in this domain
        let habConsistencies = domain.habits.map { consistency(domainID: domain.name, habitID: $0.name) }
        let domConsistency   = habConsistencies.isEmpty ? 0.0
                             : habConsistencies.reduce(0, +) / Double(habConsistencies.count)

        // Contribution to overall identity score
        let domContrib   = Double(domain.weight) * domScore / 100
        let domainRadius = CGFloat(12 + Double(domain.weight) * 0.38 * (domConsistency * 0.5 + 0.5))

        let isDomLeak = domScore < 20 && domain.weight >= 10

        nodes.append(GraphNode(
            id:            domainID,
            label:         domain.name,
            radius:        max(domainRadius, 12),
            color:         col,
            opacity:       0.3 + domConsistency * 0.7,
            contribution:  domContrib,
            consistency7d: domConsistency,
            isLeak:        isDomLeak,
            kind:          .domain(name: domain.name, colorHex: domain.colorHex,
                                   weight: domain.weight, score: domScore)
        ))

        // Identity → Domain edge; strength = domain's share of the identity score
        let idDomStrength = domScore / 100 * Double(domain.weight) / 100
        edges.append(GraphEdge(id: "id→\(domainID)", source: "identity",
                               target: domainID, strength: idDomStrength))

        // ── Habits ────────────────────────────────────────────────────────────

        let totalPts = domain.habits.reduce(0) { $0 + $1.pointWeight }

        for habit in domain.habits {
            let habitID      = "habit_\(domain.name)_\(habit.name)"
            let habCons      = consistency(domainID: domain.name, habitID: habit.name)
            let wFrac        = totalPts > 0 ? Double(habit.pointWeight) / Double(totalPts) : 0
            let habContrib   = wFrac * Double(domain.weight) * habCons

            // Size encodes score contribution
            let habRadius: CGFloat = CGFloat(7 + habContrib * 0.55)

            let isHabLeak = habCons < 0.2 && habit.pointWeight >= 30

            nodes.append(GraphNode(
                id:            habitID,
                label:         habit.name.components(separatedBy: " ").prefix(2).joined(separator: " "),
                radius:        max(habRadius, 7),
                color:         col,
                opacity:       0.28 + habCons * 0.72,
                contribution:  habContrib,
                consistency7d: habCons,
                isLeak:        isHabLeak,
                kind:          .habit(name: habit.name, pointWeight: habit.pointWeight,
                                      sensorKey: habit.sensorKey, domainName: domain.name,
                                      completionRate: habCons)
            ))

            edges.append(GraphEdge(id: "\(domainID)→\(habitID)", source: domainID,
                                   target: habitID, strength: habCons * wFrac))

            // ── Activity satellites ───────────────────────────────────────────

            if let book = habit.book {
                let bookID = "book_\(habitID)"
                nodes.append(GraphNode(
                    id:            bookID,
                    label:         book.title.components(separatedBy: " ").first ?? book.title,
                    radius:        7,
                    color:         col,
                    opacity:       0.45 + book.activityProgress * 0.55,
                    contribution:  book.activityProgress * habContrib,
                    consistency7d: habCons,
                    isLeak:        false,
                    kind:          .book(title: book.title, progress: book.activityProgress,
                                         pagesLeft: max(0, book.totalPages - book.currentPage))
                ))
                edges.append(GraphEdge(id: "\(habitID)→\(bookID)", source: habitID,
                                       target: bookID, strength: book.activityProgress))
            }

            if let lc = habit.leetCodeTrack {
                let lcID = "lc_\(habitID)"
                nodes.append(GraphNode(
                    id:            lcID,
                    label:         "LC \(lc.totalSolved)",
                    radius:        7,
                    color:         col,
                    opacity:       0.55,
                    contribution:  habContrib * 0.5,
                    consistency7d: habCons,
                    isLeak:        false,
                    kind:          .leetcode(streak: lc.streak, totalSolved: lc.totalSolved)
                ))
                edges.append(GraphEdge(id: "\(habitID)→\(lcID)", source: habitID,
                                       target: lcID,
                                       strength: min(1.0, Double(lc.streak) / 7.0)))
            }
        }
    }

    return (nodes, edges)
}
