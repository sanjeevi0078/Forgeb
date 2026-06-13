import SwiftUI
import SwiftData

struct TodayView: View {
    let identity: Identity
    let nudges: [Nudge]

    @Environment(\.modelContext)    private var modelContext
    @Environment(\.scenePhase)      private var scenePhase
    @Environment(ActiveHealthProvider.self) private var healthProvider

    @State private var showCelebration  = false
    @State private var celebrationScale: CGFloat = 0

    private var dayState: DayState? { DayState.find(for: .now, in: modelContext) }
    private var isRestDay: Bool     { dayState?.isRestDay ?? false }
    private var score: DailyScore   { computeScore(domains: identity.domains, date: .now, isRestDay: isRestDay) }

    var body: some View {
        NavigationStack {
            ZStack {
                ScrollView {
                    VStack(spacing: 0) {

                        // ── Wheel + glow ──────────────────────────────────────
                        ZStack {
                            if score.total > 70 {
                                Circle()
                                    .fill(
                                        RadialGradient(
                                            colors: [Color(hex: "7B61FF")!.opacity(0.18), .clear],
                                            center: .center, startRadius: 60, endRadius: 160
                                        )
                                    )
                                    .frame(width: 320, height: 320)
                                    .blur(radius: 30)
                                    .animation(.easeInOut(duration: 1.2), value: score.total)
                            }
                            IdentityWheelView(score: score)
                                .frame(width: 260, height: 260)
                        }
                        .padding(.top, 12)
                        .padding(.bottom, 8)

                        // ── Date + greeting ───────────────────────────────────
                        VStack(spacing: 3) {
                            Text(dateHeader)
                                .font(.caption.uppercaseSmallCaps())
                                .foregroundStyle(.white.opacity(0.28))
                            if !isRestDay {
                                Text(scoreCaption)
                                    .font(.caption2)
                                    .foregroundStyle(.white.opacity(0.38))
                            }
                        }
                        .padding(.bottom, 24)

                        // ── Nudges ────────────────────────────────────────────
                        if !nudges.isEmpty && !isRestDay {
                            nudgeStrip.padding(.horizontal, 20).padding(.bottom, 16)
                        }

                        // ── Rest-day toggle ───────────────────────────────────
                        restDayToggle.padding(.horizontal, 20).padding(.bottom, 20)

                        // ── Domain sections ───────────────────────────────────
                        VStack(spacing: 14) {
                            ForEach(identity.domains, id: \.persistentModelID) { domain in
                                domainSection(domain)
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 40)
                    }
                }

                if showCelebration { celebrationOverlay }
            }
            .background((Color(hex: "0A0A0F") ?? .black).ignoresSafeArea())
            .navigationTitle(identity.name)
            .navigationBarTitleDisplayMode(.large)
            .task          { await syncSensors() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await syncSensors() } }
            }
        }
        .onChange(of: score.total) { old, new in
            if new >= 100 && old < 100 { triggerCelebration() }
        }
    }

    // MARK: - Date header

    private var dateHeader: String {
        let f = DateFormatter(); f.dateFormat = "EEEE, MMM d"
        return f.string(from: .now)
    }

    private var scoreCaption: String {
        let s = Int(score.total)
        if s >= 90 { return "Outstanding — you're forging it today." }
        if s >= 70 { return "Strong progress — keep the streak going." }
        if s >= 40 { return "Building momentum — one more habit matters." }
        return "Every habit you tick moves the needle."
    }

    // MARK: - Sensor sync

    private func syncSensors() async {
        await healthProvider.refresh()
        SensorBridge.sync(domains: identity.domains, health: healthProvider, context: modelContext)
    }

    // MARK: - Nudge strip

    private var nudgeStrip: some View {
        VStack(spacing: 8) {
            ForEach(nudges.prefix(2)) { nudge in
                HStack(spacing: 12) {
                    Image(systemName: nudge.kind.systemImage)
                        .font(.system(size: 14))
                        .foregroundStyle(nudge.kind.color)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(nudge.headline)
                            .font(.caption.bold())
                            .foregroundStyle(.white)
                        Text(nudge.body)
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.55))
                            .lineLimit(2)
                    }
                    Spacer()
                }
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(nudge.kind.color.opacity(0.08))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(nudge.kind.color.opacity(0.18), lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    // MARK: - Rest-day toggle

    private var restDayToggle: some View {
        HStack {
            Image(systemName: isRestDay ? "moon.stars.fill" : "moon")
                .foregroundStyle(isRestDay ? .white : .white.opacity(0.35))
            Text(isRestDay ? "Rest day — recharging" : "Mark as rest day")
                .font(.subheadline).foregroundStyle(isRestDay ? .white : .white.opacity(0.35))
            Spacer()
            Toggle("", isOn: Binding(get: { isRestDay }, set: setRestDay))
                .labelsHidden().tint(.white.opacity(0.55))
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(.white.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - Domain section

    private func domainSection(_ domain: Domain) -> some View {
        let col        = Color(hex: domain.colorHex) ?? .gray
        let pct        = score.domainScores.first { $0.name == domain.name }?.score ?? 0
        let domDone    = pct >= 100
        return VStack(alignment: .leading, spacing: 10) {
            // Header
            HStack(spacing: 0) {
                // Colored accent bar
                RoundedRectangle(cornerRadius: 2)
                    .fill(col)
                    .frame(width: 3, height: 18)
                    .padding(.trailing, 10)

                Text(domain.name)
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)

                Spacer()

                // Score pill
                Text(String(format: "%.0f%%", pct))
                    .font(.caption.bold().monospacedDigit())
                    .foregroundStyle(pct > 0 ? col : .white.opacity(0.3))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(pct > 0 ? col.opacity(0.12) : .clear)
                    .clipShape(Capsule())
            }

            // Thin divider
            Rectangle().fill(col.opacity(0.12)).frame(height: 1)

            // Habits
            VStack(spacing: 2) {
                ForEach(domain.habits, id: \.persistentModelID) { habit in
                    HabitRow(habit: habit, domainColor: col)
                }
            }
        }
        .padding(16)
        .background {
            RoundedRectangle(cornerRadius: 18)
                .fill(.white.opacity(0.04))
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(col.opacity(domDone ? 0.40 : 0.10),
                                lineWidth: domDone ? 1.5 : 1)
                )
        }
        // Calm glow when this domain is fully completed
        .shadow(color: domDone ? col.opacity(0.22) : .clear, radius: 14, x: 0, y: 0)
        .animation(.easeInOut(duration: 0.5), value: domDone)
    }

    // MARK: - Rest-day logic

    private func setRestDay(_ on: Bool) {
        if let e = dayState { e.isRestDay = on }
        else { modelContext.insert(DayState(date: .now, isRestDay: on)) }
        try? modelContext.save()
    }

    // MARK: - Celebration

    private var celebrationOverlay: some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()
                .onTapGesture { dismissCelebration() }
            VStack(spacing: 20) {
                ZStack {
                    ForEach(0..<8, id: \.self) { i in
                        Circle().fill(sparkColor(i)).frame(width: 12, height: 12)
                            .offset(sparkOffset(i, scale: celebrationScale * 110))
                            .opacity(showCelebration ? 0 : 1)
                    }
                    Text("🔥").font(.system(size: 72)).scaleEffect(celebrationScale)
                }
                .frame(height: 200)
                VStack(spacing: 8) {
                    Text("Identity Forged").font(.title.bold()).foregroundStyle(.white)
                    Text("100 / 100 — you became who you wanted to be today.")
                        .font(.subheadline).foregroundStyle(.white.opacity(0.6))
                        .multilineTextAlignment(.center)
                }
                .opacity(celebrationScale > 0.8 ? 1 : 0)
                .animation(.easeIn(duration: 0.3).delay(0.4), value: celebrationScale)
                Button("Keep going") { dismissCelebration() }
                    .font(.headline).padding(.horizontal, 32).padding(.vertical, 14)
                    .background(.white).foregroundStyle(.black).clipShape(Capsule())
                    .opacity(celebrationScale > 0.8 ? 1 : 0)
                    .animation(.easeIn(duration: 0.3).delay(0.6), value: celebrationScale)
            }
            .padding(32)
        }
        .transition(.opacity)
    }

    private func sparkColor(_ i: Int) -> Color {
        [Color.yellow, .orange, .pink, .cyan, .mint, .purple, .white, .yellow][i % 8]
    }
    private func sparkOffset(_ i: Int, scale: CGFloat) -> CGSize {
        let a = Double(i) / 8.0 * .pi * 2
        return CGSize(width: cos(a) * scale, height: sin(a) * scale)
    }
    private func triggerCelebration() {
        showCelebration = true
        withAnimation(.spring(duration: 0.6, bounce: 0.4)) { celebrationScale = 1.0 }
    }
    private func dismissCelebration() {
        withAnimation(.easeOut(duration: 0.25)) { showCelebration = false; celebrationScale = 0 }
    }
}
