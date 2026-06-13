import SwiftUI

struct IdentityWheelView: View {
    let score: DailyScore
    @State private var animatedTotal: Double = 0

    var body: some View {
        if score.isRestDay {
            restDayView
        } else {
            wheelView
                .onAppear {
                    withAnimation(.easeOut(duration: 0.9)) { animatedTotal = score.total }
                }
                .onChange(of: score.total) { _, newVal in
                    withAnimation(.spring(duration: 0.5)) { animatedTotal = newVal }
                }
        }
    }

    // MARK: Wheel

    private var wheelView: some View {
        ZStack {
            // Full-ring track
            Circle()
                .stroke(.white.opacity(0.07), lineWidth: 26)

            // Per-domain arcs
            ForEach(segments) { seg in
                // Dim background span
                Circle()
                    .trim(from: seg.start, to: seg.end)
                    .stroke(
                        (Color(hex: seg.colorHex) ?? .gray).opacity(0.18),
                        style: StrokeStyle(lineWidth: 26, lineCap: .butt)
                    )
                    .rotationEffect(.degrees(-90))

                // Filled portion
                let fillEnd = seg.start + (seg.end - seg.start) * (seg.score / 100)
                Circle()
                    .trim(from: seg.start, to: max(seg.start, fillEnd))
                    .stroke(
                        Color(hex: seg.colorHex) ?? .gray,
                        style: StrokeStyle(lineWidth: 26, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.spring(duration: 0.5), value: seg.score)
            }

            // Center score
            VStack(spacing: 2) {
                Text("\(Int(animatedTotal))")
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
                Text("/ 100")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.35))
            }
        }
        .padding(14)
    }

    // MARK: Rest day

    private var restDayView: some View {
        VStack(spacing: 14) {
            Image(systemName: "moon.stars.fill")
                .font(.system(size: 44))
                .foregroundStyle(.white.opacity(0.55))
            Text("Resting")
                .font(.title2.bold())
                .foregroundStyle(.white)
            Text("and that's part of the plan.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.45))
        }
    }

    // MARK: Segment data

    private struct WheelSegment: Identifiable {
        let id: String
        let colorHex: String
        let start: Double   // 0–1 fraction of circle
        let end: Double
        let score: Double   // 0–100
    }

    private var segments: [WheelSegment] {
        let ds = score.domainScores
        guard !ds.isEmpty else { return [] }
        let totalWeight = ds.reduce(0) { $0 + $1.weight }
        guard totalWeight > 0 else { return [] }
        var pos = 0.0
        return ds.map { d in
            let span = Double(d.weight) / Double(totalWeight)
            let seg = WheelSegment(id: d.id, colorHex: d.colorHex, start: pos, end: pos + span, score: d.score)
            pos += span
            return seg
        }
    }
}
