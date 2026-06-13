import SwiftUI

// MARK: - Limb geometry (pure data, no SwiftUI)

struct LimbGeometry: Identifiable {
    var id: String { domain.name }
    let domain: Domain
    let color: Color

    // Bezier control points for the main limb
    let start: CGPoint
    let end: CGPoint
    let ctrl1: CGPoint
    let ctrl2: CGPoint

    // Visual encoding — derived from DomainSignals
    let thickness: CGFloat   // 1.5–16 pt = contribution to identity score × vitality
    let vitality: Double     // 0–1       = 7-day consistency (1=thriving, 0=withered)
    let isDormant: Bool      // rest day  = dormant (calm, recoverable), not withered
    let contribution: Double // 0–100

    // Withered: low consistency on a NON-rest day → dashed grey drooping limb
    var isWithered: Bool { !isDormant && vitality < 0.30 }

    // Urgent: in the warning zone — actively approaching withered, not yet there.
    // Pulses red to signal "act today."  Computed from stored vitality so the
    // hit-area logic and the pulse overlay can both read it without extra cost.
    var isUrgent: Bool { !isDormant && !isWithered && vitality < 0.65 }

    // Hit area: centre of the limb arc (approx t=0.5 on bezier)
    var hitCentre: CGPoint {
        let t = 0.5
        let x = pow(1-t,3)*start.x + 3*pow(1-t,2)*t*ctrl1.x + 3*(1-t)*t*t*ctrl2.x + pow(t,3)*end.x
        let y = pow(1-t,3)*start.y + 3*pow(1-t,2)*t*ctrl1.y + 3*(1-t)*t*t*ctrl2.y + pow(t,3)*end.y
        return CGPoint(x: x, y: y)
    }

    var habitBranches: [HabitBranchGeometry]
    var ghost: GhostGeometry? = nil    // nil when trend is flat or report unavailable
}

struct HabitBranchGeometry: Identifiable {
    var id: String { habit.name }
    let habit: Habit
    let branchStart: CGPoint
    let branchEnd: CGPoint
    let isComplete: Bool
    let isSensor: Bool
}

// MARK: - Ghost (Upgrade A — forecast projection)

struct GhostGeometry {
    let start: CGPoint    // = limb tip
    let end: CGPoint      // projected future position
    let ctrl1: CGPoint
    let ctrl2: CGPoint
    let opacity: Double   // absolute, not multiplied by limb opacity
    let isRising: Bool    // true = up trend; false = down — drives colour and bias
}

// MARK: - Lerp for growth tween

extension LimbGeometry {
    /// Linearly interpolates every visual property between self (from) and other (to).
    /// Non-numeric fields (domain, color, isDormant, branches) snap to `other`.
    func lerped(to other: LimbGeometry, t: Double) -> LimbGeometry {
        let s = 1 - t
        func f(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a * CGFloat(s) + b * CGFloat(t) }
        func d(_ a: Double,  _ b: Double)  -> Double  { a * s + b * t }
        func pt(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: f(a.x, b.x), y: f(a.y, b.y)) }
        return LimbGeometry(
            domain: other.domain,
            color:  other.color,
            start:  pt(start,  other.start),
            end:    pt(end,    other.end),
            ctrl1:  pt(ctrl1,  other.ctrl1),
            ctrl2:  pt(ctrl2,  other.ctrl2),
            thickness:    f(thickness,    other.thickness),
            vitality:     d(vitality,     other.vitality),
            isDormant:    other.isDormant,
            contribution: d(contribution, other.contribution),
            habitBranches: other.habitBranches,
            ghost: other.ghost          // trend doesn't change mid-tween — snap to target
        )
    }
}

// MARK: - Geometry builder

/// Pure function — no side effects, no SwiftUI.
/// Call once per render from OrganismHomeView; pass results to Canvas and hit areas.
func buildOrganismGeometry(
    size: CGSize,
    identity: Identity,
    signals: [DomainSignal],
    score: DailyScore,
    isRestDay: Bool,
    report: AnalyticsReport = .empty
) -> (limbs: [LimbGeometry], trunkStart: CGPoint, trunkEnd: CGPoint) {

    let domains = identity.domains
    guard !domains.isEmpty else {
        let cx = size.width / 2
        return ([], CGPoint(x: cx, y: size.height * 0.85), CGPoint(x: cx, y: size.height * 0.45))
    }

    let cx         = size.width / 2
    // Trunk base near bottom; core at ~46% height (visual centre accounting for safe areas)
    let trunkBase  = CGPoint(x: cx, y: size.height * 0.91)
    let trunkTip   = CGPoint(x: cx, y: size.height * 0.46)

    let n = domains.count

    // Trunk bezier control points — identical formula to drawTrunk so attachment
    // points land exactly on the rendered trunk, not a phantom line.
    let tkC1 = CGPoint(x: trunkBase.x + 4, y: trunkBase.y - 40)
    let tkC2 = CGPoint(x: trunkTip.x, y: (trunkBase.y + trunkTip.y) / 2)

    // ── Attachment stagger ──────────────────────────────────────────────────
    // Heaviest domain (rank 0) → lowest trunk attachment, widest angle.
    // Lightest domain (rank n-1) → near trunk tip, most vertical.
    // This produces the "branches at different heights" tree anatomy.
    let tLow  = 0.38   // bottom of branching zone (% along trunk from base)
    let tHigh = 0.94   // top of branching zone (just shy of core)

    var limbs: [LimbGeometry] = []

    for (rank, domain) in domains.sorted(by: { $0.weight > $1.weight }).enumerated() {
        let rankFrac = n > 1 ? Double(rank) / Double(n - 1) : 0.5

        // ── Attachment point on the trunk curve ────────────────────────────
        let attachT  = tLow + rankFrac * (tHigh - tLow)
        let attachPt = bezierPoint(t: attachT, p0: trunkBase, p1: tkC1, p2: tkC2, p3: trunkTip)

        // ── Alternating sides + narrowing fan ─────────────────────────────
        // even rank = left (-), odd rank = right (+)
        // Outer (lower) limbs fan wider; upper limbs grow more vertical.
        let side: Double = rank % 2 == 0 ? -1 : 1
        let angleFromVertical = 35.0 * (1.0 - rankFrac * 0.72)  // 35° → ~10° at top
        let angleDeg = side * angleFromVertical
        let angleRad = angleDeg * .pi / 180

        // ── Limb length: weight scale + small boost for lower limbs ────────
        let baseLen     = size.height * 0.27
        let lenScale    = 0.55 + Double(domain.weight) / 100.0 * 0.9
        let heightBoost = 1.0 + (1.0 - rankFrac) * 0.20   // 1.2× at bottom → 1.0× at top
        let limbLen     = baseLen * lenScale * heightBoost

        let cons     = domainConsistency(domain: domain, signals: signals)
        let vitality = isRestDay ? 0.55 : cons

        let dx = CGFloat(sin(angleRad)) * CGFloat(limbLen)
        let dy = CGFloat(-cos(angleRad)) * CGFloat(limbLen)
        let endPt = CGPoint(x: attachPt.x + dx, y: attachPt.y + dy)

        // ── Droop (withered) — same physics as before ──────────────────────
        let droopFrac: CGFloat = (!isRestDay && cons < 0.35)
            ? CGFloat((0.35 - cons) / 0.35) : 0
        let droop      = droopFrac * 90
        let droopedEnd = CGPoint(x: endPt.x, y: endPt.y + droop)

        let liftFrac: Double = isRestDay ? 0.20 : max(0.06, 0.06 + cons * 0.16)
        let ctrl1 = CGPoint(x: attachPt.x + dx * 0.18,
                            y: attachPt.y - CGFloat(limbLen) * liftFrac)
        let ctrl2CurlY = CGFloat(limbLen) * 0.12 - droop * 0.60
        let ctrl2 = CGPoint(x: droopedEnd.x - dx * 0.14,
                            y: droopedEnd.y + ctrl2CurlY)

        // ── Thickness / vitality encoding (unchanged) ──────────────────────
        let domScore    = score.domainScores.first { $0.name == domain.name }?.score ?? 0
        let contrib     = Double(domain.weight) * domScore / 100.0
        let normContrib = min(1.0, contrib / 20.0)
        let baseThick   = 3.5 + normContrib * 12.5
        let vitalFactor: Double = isRestDay ? 0.55 : (0.18 + cons * 0.82)
        let thickness   = max(1.5, CGFloat(baseThick * vitalFactor))

        let col = Color(hex: domain.colorHex) ?? .gray

        // ── Habit sub-branches: fork off the LIMB arc (not from core) ──────
        var branches: [HabitBranchGeometry] = []
        let habits = domain.habits
        for (j, habit) in habits.enumerated() {
            let t = habits.count > 1
                ? 0.28 + (Double(j) / Double(habits.count - 1)) * 0.52
                : 0.50
            let bPt     = bezierPoint(t: t, p0: attachPt, p1: ctrl1, p2: ctrl2, p3: droopedEnd)
            let tangent = bezierTangent(t: t, p0: attachPt, p1: ctrl1, p2: ctrl2, p3: droopedEnd)
            let perpLen: CGFloat = 18
            let perpX   = -tangent.y * perpLen
            let perpY   =  tangent.x * perpLen
            let bSide: CGFloat = j % 2 == 0 ? 1 : -1
            branches.append(HabitBranchGeometry(
                habit: habit,
                branchStart: bPt,
                branchEnd: CGPoint(x: bPt.x + perpX * bSide, y: bPt.y + perpY * bSide),
                isComplete: habit.isComplete(on: .now),
                isSensor: habit.sensorKey != nil
            ))
        }

        // ── Ghost projection (Upgrade A) ─────────────────────────────────────
        // Uses the DomainTrend from AnalyticsReport to project where this limb
        // will be in 7 days at the current trend. Flat trends get no ghost.
        var ghost: GhostGeometry? = nil
        if let trend = report.domainTrends.first(where: { $0.domainName == domain.name }),
           trend.direction != .flat {
            let strength  = min(1.0, abs(trend.percentChange) / 50.0)
            let ghostLen  = CGFloat(28 + strength * 64)  // 28–92 pt
            let isRising  = trend.direction == .up

            // Tangent at limb tip — ghost is a smooth continuation in that direction
            let tang = bezierTangent(t: 1.0, p0: attachPt, p1: ctrl1, p2: ctrl2, p3: droopedEnd)

            // Rising: slight upward pull on ghost end; declining: extra droop
            let vertBias: CGFloat = isRising
                ? -ghostLen * 0.22 * CGFloat(strength)
                :  ghostLen * 0.38 * CGFloat(strength)

            let gEnd   = CGPoint(x: droopedEnd.x + tang.x * ghostLen,
                                 y: droopedEnd.y + tang.y * ghostLen + vertBias)
            let gCtrl1 = CGPoint(x: droopedEnd.x + tang.x * ghostLen * 0.32,
                                 y: droopedEnd.y + tang.y * ghostLen * 0.32)
            let gCtrl2 = CGPoint(x: gEnd.x - tang.x * ghostLen * 0.22,
                                 y: gEnd.y - tang.y * ghostLen * 0.22 + vertBias * 0.4)

            let gOpacity: Double = isRising
                ? 0.18 + strength * 0.24   // 0.18 → 0.42 (brighter for stronger upward trend)
                : 0.10 + strength * 0.10   // 0.10 → 0.20 (dimmer, more ghostly for decline)

            ghost = GhostGeometry(start: droopedEnd, end: gEnd,
                                  ctrl1: gCtrl1, ctrl2: gCtrl2,
                                  opacity: gOpacity, isRising: isRising)
        }

        limbs.append(LimbGeometry(
            domain: domain,
            color: col,
            start: attachPt,
            end: droopedEnd,
            ctrl1: ctrl1,
            ctrl2: ctrl2,
            thickness: max(2, thickness),
            vitality: vitality,
            isDormant: isRestDay,
            contribution: contrib,
            habitBranches: branches,
            ghost: ghost
        ))
    }

    return (limbs, trunkBase, trunkTip)
}

// MARK: - Helpers

private func domainConsistency(domain: Domain, signals: [DomainSignal]) -> Double {
    let cal   = Calendar.current
    let today = Date.now
    guard !domain.habits.isEmpty else { return 0 }

    let total = (0..<7).reduce(0.0) { sum, offset -> Double in
        guard let d = cal.date(byAdding: .day, value: -offset, to: today) else { return sum }
        let hit = domain.habits.contains { habit in
            signals.contains {
                $0.domainID == domain.name &&
                $0.habitID  == habit.name &&
                cal.isDate($0.date, inSameDayAs: d) &&
                $0.value > 0.05
            }
        }
        return sum + (hit ? 1 : 0)
    }
    return total / 7.0
}

// Cubic bezier point at t — internal so OrganismCanvas can use it for trunk tapering
func bezierPoint(t: Double, p0: CGPoint, p1: CGPoint, p2: CGPoint, p3: CGPoint) -> CGPoint {
    let u = 1 - t
    let x = u*u*u*p0.x + 3*u*u*t*p1.x + 3*u*t*t*p2.x + t*t*t*p3.x
    let y = u*u*u*p0.y + 3*u*u*t*p1.y + 3*u*t*t*p2.y + t*t*t*p3.y
    return CGPoint(x: x, y: y)
}

func bezierTangent(t: Double, p0: CGPoint, p1: CGPoint, p2: CGPoint, p3: CGPoint) -> CGPoint {
    let u = 1 - t
    let dx = 3*(u*u*(p1.x-p0.x) + 2*u*t*(p2.x-p1.x) + t*t*(p3.x-p2.x))
    let dy = 3*(u*u*(p1.y-p0.y) + 2*u*t*(p2.y-p1.y) + t*t*(p3.y-p2.y))
    let len = sqrt(dx*dx + dy*dy)
    return len > 0 ? CGPoint(x: dx/len, y: dy/len) : CGPoint(x: 1, y: 0)
}
