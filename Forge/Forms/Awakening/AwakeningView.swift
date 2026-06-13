import SwiftUI

// MARK: - Awakening chooser

/// One-time Form selection screen. Shown when no IdentityForm is persisted.
/// Only Organism is selectable; Core / Ritual / Terrain show "Coming Soon."
struct AwakeningView: View {
    @Binding var chosenForm: IdentityForm?

    @State private var appeared    = false
    @State private var selecting: IdentityForm? = nil
    @State private var fadeOut     = false

    var body: some View {
        ZStack {
            voidBackground
            ParticleField()

            VStack(spacing: 0) {
                header
                    .padding(.top, 88)
                    .padding(.bottom, 52)

                formCards
                    .padding(.horizontal, 24)

                Spacer()
            }
        }
        .opacity(fadeOut ? 0 : 1)
        .onAppear {
            withAnimation(.spring(duration: 0.9)) { appeared = true }
        }
    }

    // MARK: Background

    private var voidBackground: some View {
        ZStack {
            Color(hex: "050508")?.ignoresSafeArea() ?? Color.black.ignoresSafeArea()
            // Subtle center glow
            RadialGradient(
                colors: [Color.white.opacity(0.03), .clear],
                center: .center, startRadius: 60, endRadius: 340
            )
            .ignoresSafeArea()
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(spacing: 10) {
            Text("Awaken")
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 24)

            Text("Choose the form that resonates.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.38))
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 16)
                .animation(.spring(duration: 0.9).delay(0.12), value: appeared)
        }
    }

    // MARK: Form cards

    private var formCards: some View {
        VStack(spacing: 14) {
            ForEach(IdentityForm.allCases.sorted(by: { $0.sortIndex < $1.sortIndex }), id: \.self) { form in
                FormCard(
                    form: form,
                    isSelecting: selecting == form
                ) {
                    guard form.isAvailable, selecting == nil else { return }
                    commitSelection(form)
                }
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared ? 0 : 28)
                .animation(
                    .spring(duration: 0.65).delay(Double(form.sortIndex) * 0.09 + 0.18),
                    value: appeared
                )
            }
        }
    }

    // MARK: Selection logic

    private func commitSelection(_ form: IdentityForm) {
        selecting = form
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) {
            form.save()
            withAnimation(.easeIn(duration: 0.45)) { fadeOut = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                chosenForm = form
            }
        }
    }
}

// MARK: - Form card

private struct FormCard: View {
    let form: IdentityForm
    let isSelecting: Bool
    let onTap: () -> Void

    @State private var pulse = false

    private var accent: Color { Color(hex: form.accentHex) ?? .white }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                // Icon
                ZStack {
                    Circle()
                        .fill(accent.opacity(form.isAvailable ? 0.12 : 0.05))
                        .frame(width: 48, height: 48)
                    Image(systemName: form.icon)
                        .font(.system(size: 20))
                        .foregroundStyle(accent.opacity(form.isAvailable ? 1.0 : 0.3))
                }

                // Text
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(form.displayName)
                            .font(.headline)
                            .foregroundStyle(form.isAvailable ? .white : .white.opacity(0.35))
                        if !form.isAvailable {
                            Text("SOON")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(.white.opacity(0.3))
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .overlay(Capsule().stroke(.white.opacity(0.15), lineWidth: 1))
                        }
                    }
                    Text(form.tagline)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(form.isAvailable ? 0.45 : 0.2))
                        .lineLimit(2)
                }

                Spacer()

                if form.isAvailable {
                    Image(systemName: "chevron.right")
                        .font(.caption.bold())
                        .foregroundStyle(accent.opacity(isSelecting ? 1.0 : 0.4))
                }
            }
            .padding(18)
            .background {
                RoundedRectangle(cornerRadius: 18)
                    .fill(.white.opacity(form.isAvailable ? 0.04 : 0.02))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(
                                accent.opacity(isSelecting ? 0.9 : (form.isAvailable ? 0.28 : 0.08)),
                                lineWidth: isSelecting ? 1.5 : 1
                            )
                    )
            }
            .shadow(
                color: isSelecting ? accent.opacity(0.35) : accent.opacity(form.isAvailable ? 0.08 : 0),
                radius: isSelecting ? 22 : 8, x: 0, y: 0
            )
            .scaleEffect(isSelecting ? 1.025 : (pulse ? 1.005 : 1.0))
            .animation(.spring(duration: 0.45), value: isSelecting)
            .animation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true), value: pulse)
        }
        .buttonStyle(.plain)
        .disabled(!form.isAvailable)
        .onAppear { if form.isAvailable { pulse = true } }
    }
}

// MARK: - Particle field

private struct ParticleField: View {
    // Fixed particles — deterministic so Canvas doesn't reshuffle on re-render
    private struct Particle {
        let x: CGFloat; let startY: CGFloat; let size: CGFloat; let dur: Double; let delay: Double
    }

    private static let particles: [Particle] = (0..<18).map { i in
        let seed = Double(i * 137 + 42)
        return Particle(
            x:      CGFloat((seed * 0.618).truncatingRemainder(dividingBy: 1.0)),
            startY: CGFloat((seed * 0.382).truncatingRemainder(dividingBy: 1.0)),
            size:   CGFloat(1.2 + (seed * 0.111).truncatingRemainder(dividingBy: 1.6)),
            dur:    5.0 + (seed * 0.09).truncatingRemainder(dividingBy: 4.0),
            delay:  (seed * 0.07).truncatingRemainder(dividingBy: 3.0)
        )
    }

    @State private var animate = false

    var body: some View {
        GeometryReader { geo in
            ForEach(Self.particles.indices, id: \.self) { i in
                let p = Self.particles[i]
                Circle()
                    .fill(Color.white.opacity(0.12))
                    .frame(width: p.size, height: p.size)
                    .position(
                        x: p.x * geo.size.width,
                        y: animate ? -10 : p.startY * geo.size.height
                    )
                    .animation(
                        .linear(duration: p.dur)
                            .repeatForever(autoreverses: false)
                            .delay(p.delay),
                        value: animate
                    )
            }
        }
        .allowsHitTesting(false)
        .onAppear { animate = true }
    }
}
