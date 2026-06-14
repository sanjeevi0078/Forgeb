import SwiftUI
import SwiftData

// MARK: - Organism home (M2 flagship renderer)

/// Full-screen living organism. No tab bar — the organism IS the screen.
/// Conforms to IdentityFormRenderer so it's swappable with future forms.
struct OrganismHomeView: View, IdentityFormRenderer {
    let identity: Identity
    let signals:  [DomainSignal]
    let score:    DailyScore
    let report:   AnalyticsReport
    let nudges:   [Nudge]

    @Environment(\.modelContext)   private var context
    @Environment(\.scenePhase)     private var scenePhase
    @Environment(SignalNormalizer.self) private var normalizer
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(ActiveHealthProvider.self) private var healthProvider

    // Dependency-injected — swap ActiveCoachProvider typealias in CoachProvider.swift to change
    private let coach = ActiveCoachProvider()

    @State private var cachedCoachMessage: CoachMessage? = nil

    @State private var breathScale: CGFloat = 1.0
    @State private var urgencyBeat: Bool = false      // flips to drive pulsing red rings
    @State private var selectedDomain: Domain? = nil
    @State private var selectedUrgentDomain: Domain? = nil   // quick-log sheet
    @State private var showAnalytics  = false
    @State private var showIdentity   = false
    @State private var showGraph      = false
    @State private var showSettings   = false

    // M4: rest-day toggle + celebration
    @State private var showRestDaySheet    = false
    @State private var showCelebration     = false
    @State private var celebrationScale: CGFloat = 0

    // Pass 3 — growth tween
    @State private var geoSize: CGSize = .zero
    @State private var displayLimbs: [LimbGeometry] = []
    @State private var fromLimbs: [LimbGeometry] = []
    @State private var tweenProgress: Double = 1.0
    @State private var trunkPoints: (start: CGPoint, end: CGPoint) = (.zero, .zero)

    // Wake animation
    @State private var wakeScale: CGFloat = 0.88
    @State private var wakeOpacity: Double = 0.0
    @State private var bloomRadius: CGFloat = 10
    @State private var bloomOpacity: Double = 0.0
    @State private var hasWoken: Bool = false

    // Idle life
    @State private var swayOffset: CGFloat = 0.0

    // Touch ripple
    @State private var ripplePosition: CGPoint? = nil
    @State private var rippleScale: CGFloat = 0.2
    @State private var rippleOpacity: Double = 0.0

    // Habit completion spark
    @State private var sparkBudPosition: CGPoint? = nil
    @State private var sparkBudColor: Color = .white
    @State private var sparkBudExpansion: CGFloat = 0.0
    @State private var sparkBudOpacity: Double = 0.0

    private var isRestDay: Bool {
        DayState.find(for: .now, in: context)?.isRestDay ?? false
    }
    private var todayScore: DailyScore {
        computeScore(domains: identity.domains, date: .now, isRestDay: isRestDay)
    }

    /// Stable fingerprint of semantic signal content.
    /// Changes when any habit's value changes; stays the same if normalizer
    /// re-emits identical data (avoids spurious growth tweens).
    private var signalFingerprint: String {
        signals
            .map { "\($0.domainID)-\($0.habitID ?? "")-\(String(format: "%.3f", $0.value))" }
            .sorted()
            .joined(separator: "|")
    }

    var body: some View {
        ZStack {
            // Void background
            (Color(hex: "050508") ?? Color.black).ignoresSafeArea()

            // Core glow — radiates when score is high
            coreGlow

            // Core bloom ring — expands and fades on wake
            coreBloomLayer

            // Organism + all overlays: bloom in together on first appear
            ZStack {
                // The organism
                GeometryReader { _ in
                    ZStack {
                        TimelineView(.animation(minimumInterval: 1/15, paused: reduceMotion)) { tl in
                            OrganismCanvas(
                                fromLimbs:    fromLimbs,
                                toLimbs:      displayLimbs,
                                tweenProgress: tweenProgress,
                                trunkStart:   trunkPoints.start,
                                trunkEnd:     trunkPoints.end,
                                totalScore:   score.total,
                                isRestDay:    isRestDay,
                                shimmerPhase: reduceMotion ? 0
                                    : tl.date.timeIntervalSinceReferenceDate
                                        .truncatingRemainder(dividingBy: 8.0) / 8.0
                            )
                        }
                        .scaleEffect(breathScale, anchor: .bottom)

                        // Urgency pulse rings — SwiftUI-animated, non-interactive
                        ForEach(displayLimbs.filter { $0.isUrgent }) { limb in
                            let ringD = limb.thickness + 24
                            Circle()
                                .stroke(Color(hex: "FF9F0A")!, lineWidth: 2.0)
                                .frame(width: ringD, height: ringD)
                                .opacity(reduceMotion ? 0.65 : (urgencyBeat ? 0.72 : 0.28))
                                .scaleEffect(reduceMotion ? 1.0 : (urgencyBeat ? 1.30 : 0.78))
                                .blur(radius: reduceMotion ? 0 : (urgencyBeat ? 6 : 1))
                                .animation(
                                    reduceMotion ? .none :
                                        .easeInOut(duration: 1.8).repeatForever(autoreverses: true),
                                    value: urgencyBeat
                                )
                                .position(limb.hitCentre)
                                .allowsHitTesting(false)
                        }

                        // Hit areas — ripple + haptic on tap, then open sheet
                        ForEach(displayLimbs) { limb in
                            Button {
                                triggerRipple(at: limb.hitCentre)
                                UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                                if limb.isUrgent {
                                    selectedUrgentDomain = limb.domain
                                } else {
                                    selectedDomain = limb.domain
                                }
                            } label: {
                                Circle()
                                    .fill(Color.clear)
                                    .frame(width: 70, height: 70)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .position(limb.hitCentre)
                        }

                        // Touch ripple ring — expands and fades at tap point
                        if let rp = ripplePosition {
                            Circle()
                                .stroke(.white.opacity(0.55), lineWidth: 1.0)
                                .frame(width: 56, height: 56)
                                .scaleEffect(rippleScale)
                                .opacity(rippleOpacity)
                                .position(rp)
                                .allowsHitTesting(false)
                        }

                        // Habit completion spark — bursts at the logged limb's bud
                        if let sp = sparkBudPosition {
                            ForEach(0..<6, id: \.self) { i in
                                Circle()
                                    .fill(sparkBudColor)
                                    .frame(width: 5, height: 5)
                                    .offset(habitSparkOffset(i, expansion: sparkBudExpansion))
                                    .opacity(sparkBudOpacity)
                            }
                            .position(sp)
                            .allowsHitTesting(false)
                        }
                    }
                    // Capture size and seed initial geometry; trigger wake on first layout
                    .onGeometryChange(for: CGSize.self, of: { $0.size }) { newSize in
                        guard newSize != geoSize, newSize.width > 0 else { return }
                        geoSize = newSize
                        let g = buildOrganismGeometry(
                            size: newSize, identity: identity,
                            signals: signals, score: score, isRestDay: isRestDay, report: report
                        )
                        displayLimbs  = g.limbs
                        fromLimbs     = g.limbs
                        tweenProgress = 1.0
                        trunkPoints   = (g.trunkStart, g.trunkEnd)
                        if !hasWoken {
                            hasWoken = true
                            DispatchQueue.main.async { triggerWakeAnimation() }
                        }
                    }
                }
                .scaleEffect(breathScale, anchor: .bottom)
                .offset(x: swayOffset)

                // Particle motes — ambient life rising from the core
                particleMotes

                scoreLabel
                identityHeader
                coachCard
                nudgePill
                edgeControls
            }
            .scaleEffect(wakeScale, anchor: .bottom)
            .opacity(wakeOpacity)

            // Identity Forged celebration overlay
            if showCelebration { celebrationOverlay }
        }
        .sheet(item: $selectedDomain) { domain in
            DomainDetailSheet(domain: domain)
                .environment(healthProvider)
                .onDisappear {
                    Task { await normalizer.refresh(domains: identity.domains) }
                }
        }
        .sheet(item: $selectedUrgentDomain) { domain in
            QuickLogSheet(domain: domain)
                .environment(healthProvider)
                .onDisappear {
                    // Habit logged → refresh signals → limb may leave urgency zone →
                    // growth tween plays showing the recovery.
                    Task { await normalizer.refresh(domains: identity.domains) }
                }
        }
        .sheet(isPresented: $showAnalytics) {
            AnalyticsView(identity: identity, report: report, nudges: nudges)
        }
        .sheet(isPresented: $showIdentity) {
            IdentityTabView(identity: identity)
        }
        .sheet(isPresented: $showGraph) {
            IdentityGraphView(
                identity: identity,
                report: report,
                signals: signals,
                nudges: nudges
            )
        }
        .onAppear {
            startBreathing()
            startUrgencyPulse()
            startSway()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task {
                    await healthProvider.refresh()
                    SensorBridge.sync(domains: identity.domains, health: healthProvider, context: context)
                    await normalizer.refresh(domains: identity.domains)
                    WatchSender.shared.send(identity: identity, score: todayScore)
                }
            }
        }
        .onChange(of: todayScore.total) { old, new in
            WatchSender.shared.send(identity: identity, score: todayScore)
            if new >= 100 && old < 100 { triggerCelebration() }
        }
        .sheet(isPresented: $showRestDaySheet) {
            RestDaySheet(identity: identity) {
                Task { await normalizer.refresh(domains: identity.domains) }
            }
        }
        // Signals updated after habit sheet dismisses → grow/shrink limbs with spring tween
        .onChange(of: signalFingerprint) { _, _ in
            rebuildWithTween()
        }
        .preferredColorScheme(.dark)
        // Load coach message whenever analytics report refreshes (async, provider-agnostic)
        .task(id: report.generatedAt) {
            let facts = CoachFacts.build(
                report: report,
                nudges: nudges,
                identityScore: score.total,
                isRestDay: isRestDay
            )
            cachedCoachMessage = await coach.coachMessage(from: facts)
        }
    }

    // MARK: - Breathing

    private func startBreathing() {
        guard !reduceMotion else { return }
        withAnimation(
            .easeInOut(duration: 3.2)
            .repeatForever(autoreverses: true)
        ) {
            breathScale = 1.028
        }
    }

    /// Flips urgencyBeat once; the ring views carry their own .animation(repeatForever)
    /// so they oscillate independently. Period = 1.8 s, distinct from 3.2 s breathing.
    /// reduceMotion: urgencyBeat is never set; static ring is drawn at constant opacity.
    private func startUrgencyPulse() {
        guard !reduceMotion else { return }
        urgencyBeat = true
    }

    // MARK: - Sway

    private func startSway() {
        guard !reduceMotion else { return }
        withAnimation(
            .easeInOut(duration: 5.1)
            .repeatForever(autoreverses: true)
            .delay(2.0)
        ) {
            swayOffset = 2.5
        }
    }

    // MARK: - Touch ripple

    private func triggerRipple(at pos: CGPoint) {
        guard !reduceMotion else { return }
        ripplePosition = pos
        rippleScale = 0.2; rippleOpacity = 0.75
        withAnimation(.easeOut(duration: 0.55)) {
            rippleScale = 2.0; rippleOpacity = 0.0
        }
    }

    // MARK: - Habit completion spark

    private func triggerHabitSpark(at position: CGPoint, color: Color) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        sparkBudPosition = position
        sparkBudColor = color
        sparkBudExpansion = 0.1; sparkBudOpacity = 0.90
        withAnimation(.easeOut(duration: 0.52)) {
            sparkBudExpansion = 1.0; sparkBudOpacity = 0.0
        }
    }

    private func habitSparkOffset(_ i: Int, expansion: CGFloat) -> CGSize {
        let a = Double(i) / 6.0 * .pi * 2
        return CGSize(width: cos(a) * expansion * 32, height: sin(a) * expansion * 32)
    }

    // MARK: - Wake animation

    private func triggerWakeAnimation() {
        guard !reduceMotion else {
            wakeScale = 1.0; wakeOpacity = 1.0; return
        }
        // Core bloom: ring expands from nucleus and fades
        bloomRadius = 10; bloomOpacity = 0.52
        withAnimation(.easeOut(duration: 1.15)) {
            bloomRadius = 92; bloomOpacity = 0.0
        }
        // Organism: blooms up from slightly compressed, fades in
        withAnimation(.spring(duration: 0.85, bounce: 0.10).delay(0.08)) {
            wakeScale = 1.0; wakeOpacity = 1.0
        }
    }

    // MARK: - Growth tween (Pass 3)

    /// Recomputes limb geometry from current signals and, if not the first render,
    /// animates the Canvas from the previous shape to the new one.
    /// Called whenever signals change (e.g., after a habit is checked and the sheet dismisses).
    private func rebuildWithTween() {
        guard geoSize.width > 0 else { return }
        let g = buildOrganismGeometry(
            size: geoSize, identity: identity,
            signals: signals, score: score, isRestDay: isRestDay, report: report
        )
        trunkPoints = (g.trunkStart, g.trunkEnd)

        // Find the first limb whose vitality meaningfully improved — habit was just logged
        let improvedLimb = g.limbs.first { newL in
            let oldV = displayLimbs.first(where: { $0.id == newL.id })?.vitality ?? -1
            return newL.vitality > oldV + 0.01
        }

        guard !reduceMotion, !displayLimbs.isEmpty else {
            displayLimbs  = g.limbs
            fromLimbs     = g.limbs
            tweenProgress = 1.0
            if let limb = improvedLimb { triggerHabitSpark(at: limb.end, color: limb.color) }
            return
        }

        // Capture current display as the "from" snapshot, then animate to the new shape.
        fromLimbs    = displayLimbs
        displayLimbs = g.limbs
        tweenProgress = 0

        // Defer so SwiftUI commits tweenProgress=0 before the spring runs.
        Task { @MainActor in
            withAnimation(.spring(duration: 0.65, bounce: 0.15)) {
                tweenProgress = 1.0
            }
        }

        // Spark fires mid-tween so it appears as the limb brightens
        if let limb = improvedLimb {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                triggerHabitSpark(at: limb.end, color: limb.color)
            }
        }
    }

    // MARK: - Core glow

    private var coreGlow: some View {
        GeometryReader { geo in
            let cx = geo.size.width / 2
            let cy = geo.size.height * 0.46  // matches trunkTip — the actual core position
            let intensity = score.total / 100
            RadialGradient(
                colors: [
                    Color(hex: "7B61FF")!.opacity(0.10 + intensity * 0.16),
                    .clear
                ],
                center: .center, startRadius: 14, endRadius: 220
            )
            .frame(width: 440, height: 440)
            .position(x: cx, y: cy)
            .animation(.easeInOut(duration: 1.0), value: score.total)
        }
        .allowsHitTesting(false)
    }

    // MARK: - Core bloom (wake animation)

    private var coreBloomLayer: some View {
        GeometryReader { geo in
            let cx = geo.size.width / 2
            let cy = geo.size.height * 0.46
            Circle()
                .stroke(Color(hex: "7B61FF")!.opacity(bloomOpacity), lineWidth: 1.8)
                .frame(width: bloomRadius * 2, height: bloomRadius * 2)
                .position(x: cx, y: cy)
        }
        .allowsHitTesting(false)
    }

    // MARK: - Score label (woven in near trunk root)

    private var scoreLabel: some View {
        // Small score lives inside the core circle — not a hero number, just a reference
        GeometryReader { geo in
            VStack(spacing: 1) {
                Text("\(Int(score.total))")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.70))
                    .contentTransition(.numericText())
                if isRestDay {
                    Text("rest")
                        .font(.system(size: 8, weight: .medium))
                        .foregroundStyle(.white.opacity(0.30))
                }
            }
            .position(x: geo.size.width / 2, y: geo.size.height * 0.46)
        }
        .allowsHitTesting(false)
    }

    // MARK: - Particle motes (idle life)

    private var particleMotes: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: 1/15, paused: reduceMotion)) { tl in
                let t = tl.date.timeIntervalSinceReferenceDate
                let cx = geo.size.width / 2
                let cy = geo.size.height * 0.46
                ForEach(0..<5, id: \.self) { i in
                    let phase = (t * 0.09 + Double(i) * 0.20)
                        .truncatingRemainder(dividingBy: 1.0)
                    let angle = Double(i) / 5.0 * .pi * 2
                    let x = cx + CGFloat(cos(angle + t * 0.07)) * 22
                    let y = cy - CGFloat(phase) * 115 - 8
                    let alpha = (phase < 0.12 ? phase / 0.12
                                 : phase > 0.80 ? (1 - phase) / 0.20 : 1.0) * 0.38
                    Circle()
                        .fill(moteColor(i))
                        .frame(width: 2.5, height: 2.5)
                        .position(x: x, y: y)
                        .opacity(alpha)
                }
            }
        }
        .allowsHitTesting(false)
    }

    private func moteColor(_ i: Int) -> Color {
        let palette: [Color] = displayLimbs.isEmpty
            ? [Color(hex: "7B61FF")!, .cyan, .mint, .orange, .pink]
            : displayLimbs.prefix(5).map { $0.color }
        return palette[i % max(1, palette.count)]
    }

    // MARK: - Identity header + greeting

    private var identityHeader: some View {
        VStack(spacing: 4) {
            Text(identity.name)
                .font(.system(size: 10, weight: .medium))
                .tracking(1.4)
                .foregroundStyle(.white.opacity(0.22))
            Text(dailyGreeting)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white.opacity(0.52))
                .transition(.opacity.combined(with: .move(edge: .top)))
        }
        .padding(.top, 54)
        .frame(maxWidth: .infinity)
        .frame(maxHeight: .infinity, alignment: .top)
        .allowsHitTesting(false)
    }

    // MARK: - Daily greeting

    private var dailyGreeting: String {
        if isRestDay { return pickRestGreeting() }
        return pickAnalyticsGreeting() ?? pickTimeGreeting()
    }

    private func pickTimeGreeting() -> String {
        let hour = Calendar.current.component(.hour, from: .now)
        let morning   = ["Morning.", "New day.", "Let's go."]
        let afternoon = ["Afternoon.", "Midday.", "Keep going."]
        let evening   = ["Evening.", "Almost there.", "Finish well."]
        let night     = ["Still at it.", "Late session.", "Deep work."]
        switch hour {
        case 5..<12:  return morning[greetPick(morning.count)]
        case 12..<17: return afternoon[greetPick(afternoon.count)]
        case 17..<22: return evening[greetPick(evening.count)]
        default:      return night[greetPick(night.count)]
        }
    }

    private func pickAnalyticsGreeting() -> String? {
        if score.total >= 80 {
            return ["Strong day.", "You're on it.", "Flowing today."][greetPick(3)]
        }
        if let best = report.domainTrends
            .filter({ $0.direction == .up && $0.percentChange >= 15 })
            .max(by: { $0.percentChange < $1.percentChange }) {
            return "\(best.domainName) thriving."
        }
        if report.identityTrend.direction == .up && report.identityTrend.weekOverWeekChange >= 8 {
            return ["Good week.", "Momentum building.", "Trending up."][greetPick(3)]
        }
        return nil
    }

    private func pickRestGreeting() -> String {
        return ["Rest well.", "Recovery day.", "Intentional rest."][greetPick(3)]
    }

    private func greetPick(_ n: Int) -> Int {
        let day = Calendar.current.ordinality(of: .day, in: .era, for: .now) ?? 1
        var x = UInt64(bitPattern: Int64(day &* 6_364_136_223_846_793_005))
        x ^= x >> 33; x = x &* 0xff51afd7ed558ccd; x ^= x >> 33
        return Int(x % UInt64(n))
    }

    // MARK: - Coach card (data-grounded insight, async-loaded)

    private var coachCard: some View {
        VStack {
            if let msg = cachedCoachMessage {
                VStack(alignment: .leading, spacing: 6) {
                    Text(msg.headline)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.90))
                        .lineLimit(1)
                    Text(msg.body)
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(3)
                    if let action = msg.suggestedAction {
                        Text(action)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Color(hex: "7B61FF")!.opacity(0.80))
                            .lineLimit(2)
                            .padding(.top, 2)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(maxWidth: 280, alignment: .leading)
                .background(.black.opacity(0.55))
                .background(.ultraThinMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .shadow(color: .black.opacity(0.3), radius: 12, x: 0, y: 4)
                .padding(.top, 108)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
            Spacer()
        }
        .animation(.easeInOut(duration: 0.4), value: cachedCoachMessage?.headline)
        .allowsHitTesting(false)
    }

    // MARK: - Nudge pill (single highest-leverage action, surfaced directly)

    private var nudgePill: some View {
        VStack {
            Spacer()
            if let nudge = nudges.first, !isRestDay {
                HStack(spacing: 8) {
                    Image(systemName: nudge.kind.systemImage)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(nudge.kind.color)
                    Text(nudge.headline)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.80))
                        .lineLimit(1)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.black.opacity(0.55))
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .shadow(color: nudge.kind.color.opacity(0.28), radius: 8, x: 0, y: 2)
                .padding(.bottom, 100)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .animation(.easeInOut(duration: 0.4), value: nudges.first?.headline)
        .allowsHitTesting(false)
    }

    // MARK: - Edge controls

    private var edgeControls: some View {
        VStack {
            Spacer()
            HStack {
                controlButton(icon: "person.fill", label: "Identity") {
                    showIdentity = true
                }

                Spacer()

                controlButton(icon: "point.3.connected.trianglepath.dotted", label: "Graph") {
                    showGraph = true
                }

                Spacer()

                // Rest-day moon — central emotional control
                controlButton(
                    icon: isRestDay ? "moon.stars.fill" : "moon",
                    label: isRestDay ? "Resting" : "Rest Day",
                    tint: isRestDay ? Color(hex: "64D2FF")! : nil
                ) {
                    showRestDaySheet = true
                }

                Spacer()

                controlButton(icon: "chart.xyaxis.line", label: "Analytics") {
                    showAnalytics = true
                }
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 44)
        }
    }

    private func controlButton(icon: String, label: String, tint: Color? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 18))
                    .foregroundStyle(tint ?? .white.opacity(0.45))
                Text(label)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(tint?.opacity(0.7) ?? .white.opacity(0.25))
            }
            .frame(width: 52, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Celebration

    private var celebrationOverlay: some View {
        ZStack {
            // Warm dark overlay — companion warmth, not cold void
            Color(hex: "0A0400")!.opacity(0.90).ignoresSafeArea()
                .onTapGesture { dismissCelebration() }

            VStack(spacing: 20) {
                ZStack {
                    // 12 domain-colored sparks spread across the organism space
                    ForEach(0..<12, id: \.self) { i in
                        Circle()
                            .fill(celebrationSparkColor(i))
                            .frame(width: 10, height: 10)
                            .offset(sparkOffset(i, scale: celebrationScale * 138))
                            .opacity(showCelebration ? 0 : 1)
                    }
                    Text("🔥")
                        .font(.system(size: 72))
                        .scaleEffect(celebrationScale)
                }
                .frame(height: 200)
                VStack(spacing: 8) {
                    Text("Identity Forged")
                        .font(.title.bold()).foregroundStyle(.white)
                    Text("100 / 100 — you became who you wanted to be today.")
                        .font(.subheadline).foregroundStyle(.white.opacity(0.6))
                        .multilineTextAlignment(.center)
                }
                .opacity(celebrationScale > 0.8 ? 1 : 0)
                .animation(.easeIn(duration: 0.3).delay(0.4), value: celebrationScale)

                Button("Keep going") { dismissCelebration() }
                    .font(.headline)
                    .padding(.horizontal, 32).padding(.vertical, 14)
                    .background(.white).foregroundStyle(.black).clipShape(Capsule())
                    .opacity(celebrationScale > 0.8 ? 1 : 0)
                    .animation(.easeIn(duration: 0.3).delay(0.6), value: celebrationScale)
            }
            .padding(32)
        }
        .transition(.opacity)
    }

    private func celebrationSparkColor(_ i: Int) -> Color {
        // Use domain colors for the first limbs, then fall back to accent palette
        let accents: [Color] = [.yellow, .orange, .pink, .cyan, .mint, .purple]
        if i < displayLimbs.count { return displayLimbs[i % displayLimbs.count].color }
        return accents[i % accents.count]
    }
    private func sparkOffset(_ i: Int, scale: CGFloat) -> CGSize {
        let a = Double(i) / 12.0 * .pi * 2
        return CGSize(width: cos(a) * scale, height: sin(a) * scale)
    }
    private func triggerCelebration() {
        showCelebration = true
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation(.spring(duration: 0.6, bounce: 0.4)) { celebrationScale = 1.0 }
    }
    private func dismissCelebration() {
        withAnimation(.easeOut(duration: 0.25)) { showCelebration = false; celebrationScale = 0 }
    }
}

// MARK: - Organism Canvas

/// Pure Canvas renderer — reads pre-computed LimbGeometry, draws nothing interactive.
/// Conforms to Animatable so SwiftUI interpolates tweenProgress frame-by-frame,
/// causing the Canvas to redraw with lerped geometry on every animation tick.
/// Breathing is handled externally via .scaleEffect on the parent.
private struct OrganismCanvas: View, Animatable {
    let fromLimbs:  [LimbGeometry]
    let toLimbs:    [LimbGeometry]
    var tweenProgress: Double        // mutated by SwiftUI's Animatable machinery
    let trunkStart: CGPoint
    let trunkEnd:   CGPoint
    let totalScore: Double
    let isRestDay:  Bool
    let shimmerPhase: Double         // 0 = disabled (reduce motion); 0–1 cyclic

    // Animatable conformance: SwiftUI interpolates this Double between frames,
    // which makes body re-execute with intermediate values → Canvas redraws.
    var animatableData: Double {
        get { tweenProgress }
        set { tweenProgress = newValue }
    }

    /// Limbs interpolated between the previous snapshot and the new geometry.
    private var activeLimbs: [LimbGeometry] {
        guard tweenProgress < 0.999, !fromLimbs.isEmpty else { return toLimbs }
        return toLimbs.map { to in
            guard let from = fromLimbs.first(where: { $0.id == to.id }) else { return to }
            return from.lerped(to: to, t: tweenProgress)
        }
    }

    var body: some View {
        Canvas { ctx, _ in
            drawTrunk(ctx)
            drawCore(ctx)
            for limb in activeLimbs { drawLimb(ctx, limb) }
        }
    }

    // MARK: Trunk

    private func drawTrunk(_ ctx: GraphicsContext) {
        let c1 = CGPoint(x: trunkStart.x + 4, y: trunkStart.y - 40)
        let c2 = CGPoint(x: trunkEnd.x, y: (trunkStart.y + trunkEnd.y) / 2)

        var fullPath = Path()
        fullPath.move(to: trunkStart)
        fullPath.addCurve(to: trunkEnd, control1: c1, control2: c2)

        let baseOpacity = isRestDay ? 0.20 : 0.28
        let coreOpacity = isRestDay ? 0.38 : (0.50 + totalScore / 100 * 0.22)

        // Pass 1 — wide dark silhouette; fades into background so only the
        // bottom half reads as thicker, creating the taper without geometry tricks.
        ctx.stroke(fullPath,
                   with: .color(.white.opacity(0.06)),
                   style: StrokeStyle(lineWidth: 26, lineCap: .round))

        // Pass 2 — main gradient stroke (narrower than silhouette → visible taper at base)
        ctx.stroke(fullPath,
                   with: .linearGradient(
                       Gradient(colors: [
                           Color.white.opacity(baseOpacity),
                           Color(hex: "7B61FF")!.opacity(coreOpacity)
                       ]),
                       startPoint: trunkStart,
                       endPoint: trunkEnd
                   ),
                   style: StrokeStyle(lineWidth: 11, lineCap: .round))

        // Pass 3 — narrow bright glow on the upper third only (thinnest = taper complete)
        let upperStart = bezierPoint(t: 0.62, p0: trunkStart, p1: c1, p2: c2, p3: trunkEnd)
        var upperPath = Path()
        upperPath.move(to: upperStart)
        upperPath.addLine(to: trunkEnd)
        ctx.stroke(upperPath,
                   with: .color(Color(hex: "7B61FF")!.opacity(coreOpacity * 0.38)),
                   style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
    }

    // MARK: Core

    private func drawCore(_ ctx: GraphicsContext) {
        // Outer halo — soft purple disc at the hub where trunk meets limbs
        let outerR: CGFloat = 22
        let outerRect = CGRect(x: trunkEnd.x - outerR, y: trunkEnd.y - outerR,
                               width: outerR * 2, height: outerR * 2)
        ctx.fill(Path(ellipseIn: outerRect),
                 with: .color(Color(hex: "7B61FF")!.opacity(0.14)))

        // Inner bright nucleus
        let innerR: CGFloat = 12
        let innerRect = CGRect(x: trunkEnd.x - innerR, y: trunkEnd.y - innerR,
                               width: innerR * 2, height: innerR * 2)
        ctx.fill(Path(ellipseIn: innerRect),
                 with: .color(Color(hex: "7B61FF")!.opacity(0.26)))
    }

    // MARK: Limb

    private func drawLimb(_ ctx: GraphicsContext, _ limb: LimbGeometry) {
        let opacity = limbOpacity(limb)
        let col = limb.color   // always domain colour — companion never punishes with grey

        // ── Thriving glow: soft halo behind high-vitality limbs ───────────────
        if limb.vitality >= 0.75 && !limb.isDormant {
            var glowPath = Path()
            glowPath.move(to: limb.start)
            glowPath.addCurve(to: limb.end, control1: limb.ctrl1, control2: limb.ctrl2)
            ctx.stroke(glowPath,
                       with: .color(col.opacity(0.12 + (limb.vitality - 0.75) * 0.28)),
                       style: StrokeStyle(lineWidth: limb.thickness + 12, lineCap: .round))
        }

        // ── Shimmer: bright dot traveling along thriving limbs ────────────────
        if shimmerPhase > 0 && limb.vitality >= 0.70 && !limb.isDormant {
            let vFrac = min(1.0, (limb.vitality - 0.70) / 0.30)
            let phaseOffset = Double(abs(limb.domain.name.hashValue % 97)) / 97.0
            let t = (shimmerPhase + phaseOffset).truncatingRemainder(dividingBy: 1.0)
            let sAlpha = sin(t * .pi) * vFrac * 0.62
            let sPos = bezierPoint(t: t, p0: limb.start, p1: limb.ctrl1, p2: limb.ctrl2, p3: limb.end)
            let sR: CGFloat = 2.8
            let sRect = CGRect(x: sPos.x - sR, y: sPos.y - sR, width: sR * 2, height: sR * 2)
            ctx.fill(Path(ellipseIn: sRect), with: .color(.white.opacity(sAlpha)))
        }

        // ── Main limb arc ─────────────────────────────────────────────────────
        var limbPath = Path()
        limbPath.move(to: limb.start)
        limbPath.addCurve(to: limb.end, control1: limb.ctrl1, control2: limb.ctrl2)

        ctx.stroke(limbPath, with: .color(col.opacity(opacity)),
                   style: StrokeStyle(lineWidth: limb.thickness, lineCap: .round))

        // ── Tip bud — always domain-coloured, never a dead nub ───────────────
        // Neglect (vitality < 0.30, not a rest day): small closed bud — quiet, not punishing
        let isDormantLow = !limb.isDormant && limb.vitality < 0.30
        let tipR: CGFloat = isDormantLow
            ? 2.8 + limb.thickness * 0.16   // small closed bud: resting
            : 4.5 + limb.thickness * 0.35   // full bud: thriving or urgent
        let tipRect = CGRect(x: limb.end.x - tipR, y: limb.end.y - tipR,
                             width: tipR * 2, height: tipR * 2)
        ctx.fill(Path(ellipseIn: tipRect), with: .color(col.opacity(opacity)))
        if !isDormantLow {
            let dotR = tipR * 0.44
            let dotRect = CGRect(x: limb.end.x - dotR, y: limb.end.y - dotR,
                                 width: dotR * 2, height: dotR * 2)
            ctx.fill(Path(ellipseIn: dotRect), with: .color(.white.opacity(opacity * 0.62)))
        }

        // ── Ghost projection (Upgrade A) ─────────────────────────────────────
        // Drawn after bud so it reads as an extension beyond the present state.
        if let g = limb.ghost {
            var ghostPath = Path()
            ghostPath.move(to: g.start)
            ghostPath.addCurve(to: g.end, control1: g.ctrl1, control2: g.ctrl2)

            // Rising ghost keeps domain colour; declining ghost fades to grey
            let ghostCol: Color = g.isRising ? col : .gray
            let ghostWidth = max(0.8, limb.thickness * 0.32)
            ctx.stroke(ghostPath,
                       with: .color(ghostCol.opacity(g.opacity)),
                       style: StrokeStyle(lineWidth: ghostWidth, lineCap: .round,
                                          dash: [3, 8]))

            // Open ring at ghost tip (rising only) — "potential bud", not a filled bud
            if g.isRising {
                let rR: CGFloat = 3.2
                let rRect = CGRect(x: g.end.x - rR, y: g.end.y - rR, width: rR * 2, height: rR * 2)
                ctx.stroke(Path(ellipseIn: rRect),
                           with: .color(ghostCol.opacity(g.opacity * 0.75)),
                           style: StrokeStyle(lineWidth: 0.8))
            }
        }

        // ── Habit branches ────────────────────────────────────────────────────
        for branch in limb.habitBranches {
            drawBranch(ctx, branch, limbColor: col, limbOpacity: opacity)
        }
    }

    // MARK: Branch

    private func drawBranch(
        _ ctx: GraphicsContext,
        _ branch: HabitBranchGeometry,
        limbColor: Color,
        limbOpacity: Double
    ) {
        // Sub-branches are intentionally subtle — they are detail, not signal.
        // Domain limb thickness/colour/droop is the primary legibility layer.
        let done     = branch.isComplete
        let bOpacity: Double = done ? limbOpacity * 0.50 : limbOpacity * 0.20
        let bWidth: CGFloat  = done ? 0.9 : 0.65

        var bPath = Path()
        bPath.move(to: branch.branchStart)
        let midX = (branch.branchStart.x + branch.branchEnd.x) / 2
        let midY = (branch.branchStart.y + branch.branchEnd.y) / 2 - 3
        bPath.addQuadCurve(to: branch.branchEnd, control: CGPoint(x: midX, y: midY))
        ctx.stroke(bPath, with: .color(limbColor.opacity(bOpacity)),
                   style: StrokeStyle(lineWidth: bWidth, lineCap: .round))

        // Smaller buds — just dots, no rings (rings added visual noise)
        let budR: CGFloat = done ? 2.8 : 1.8
        let budRect = CGRect(x: branch.branchEnd.x - budR, y: branch.branchEnd.y - budR,
                             width: budR * 2, height: budR * 2)
        ctx.fill(Path(ellipseIn: budRect), with: .color(limbColor.opacity(bOpacity)))
    }

    // MARK: Opacity helpers

    /// Companion opacity — never punishing:
    ///   Thriving  (≥ 0.70) → 0.82–1.0    bright, full colour
    ///   Fading    (0.30–0.70) → 0.38–0.82  gently dimming
    ///   Resting   (< 0.30)    → 0.16–0.38  dim and curled — quiet, not dead
    ///   Rest-day  (isDormant) → 0.42        calm, even
    private func limbOpacity(_ limb: LimbGeometry) -> Double {
        if limb.isDormant { return 0.42 }
        let v = limb.vitality
        if v >= 0.70 { return 0.82 + (v - 0.70) / 0.30 * 0.18 }
        if v >= 0.30 { return 0.38 + (v - 0.30) / 0.40 * 0.44 }
        return 0.16 + v / 0.30 * 0.22   // 0.16 at v=0 → 0.38 at v=0.30
    }
}
