import SwiftUI

struct WatchContentView: View {
    @EnvironmentObject private var model: WatchScoreModel

    var body: some View {
        if let snap = model.snapshot {
            WatchScoreView(snapshot: snap)
        } else {
            VStack(spacing: 8) {
                Image(systemName: "bolt.horizontal.iphone")
                    .font(.system(size: 28))
                    .foregroundStyle(.white.opacity(0.4))
                Text("Waiting for\nForge on iPhone")
                    .font(.caption2)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.5))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(red: 0.04, green: 0.04, blue: 0.06))
        }
    }
}

// MARK: - Score view

struct WatchScoreView: View {
    let snapshot: WatchScoreSnapshot

    var body: some View {
        ZStack {
            Color(red: 0.04, green: 0.04, blue: 0.06).ignoresSafeArea()

            VStack(spacing: 6) {
                Text(snapshot.identityName)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.4))

                ZStack {
                    WatchWheelView(snapshot: snapshot)
                        .frame(width: 100, height: 100)
                }

                if snapshot.isRestDay {
                    Text("Rest day")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.45))
                } else {
                    Text(formattedTime)
                        .font(.system(size: 9))
                        .foregroundStyle(.white.opacity(0.25))
                }
            }
        }
    }

    private var formattedTime: String {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return "Updated \(f.string(from: snapshot.sentAt))"
    }
}

// MARK: - Wheel (watch-sized ring chart)

struct WatchWheelView: View {
    let snapshot: WatchScoreSnapshot
    @State private var animated: Double = 0

    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.07), lineWidth: 14)

            ForEach(segments.indices, id: \.self) { i in
                let seg = segments[i]
                Circle()
                    .trim(from: seg.start, to: seg.end)
                    .stroke((hexColor(seg.colorHex) ?? .gray).opacity(0.18),
                            style: StrokeStyle(lineWidth: 14, lineCap: .butt))
                    .rotationEffect(.degrees(-90))

                let fillEnd = seg.start + (seg.end - seg.start) * (seg.score / 100)
                Circle()
                    .trim(from: seg.start, to: max(seg.start, fillEnd))
                    .stroke(hexColor(seg.colorHex) ?? .gray,
                            style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.spring(duration: 0.5), value: seg.score)
            }

            VStack(spacing: 0) {
                Text("\(Int(animated))")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
                Text("/ 100")
                    .font(.system(size: 8))
                    .foregroundStyle(.white.opacity(0.35))
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.8)) { animated = snapshot.total }
        }
        .onChange(of: snapshot.total) { _, v in
            withAnimation(.spring(duration: 0.4)) { animated = v }
        }
    }

    private struct Seg { let colorHex: String; let start: Double; let end: Double; let score: Double }

    private var segments: [Seg] {
        let total = snapshot.domains.reduce(0) { $0 + $1.weight }
        guard total > 0 else { return [] }
        var pos = 0.0
        return snapshot.domains.map { d in
            let span = Double(d.weight) / Double(total)
            let s = Seg(colorHex: d.colorHex, start: pos, end: pos + span, score: d.score)
            pos += span
            return s
        }
    }

    private func hexColor(_ hex: String) -> Color? {
        let h = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard h.count == 6, let val = UInt64(h, radix: 16) else { return nil }
        return Color(
            red:   Double((val >> 16) & 0xFF) / 255,
            green: Double((val >>  8) & 0xFF) / 255,
            blue:  Double( val        & 0xFF) / 255
        )
    }
}
