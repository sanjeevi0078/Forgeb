import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(SignalNormalizer.self) private var normalizer
    @Query private var identities: [Identity]

    // Chosen form — read from UserDefaults once, then driven by AwakeningView binding
    @State private var chosenForm: IdentityForm? = IdentityForm.saved

    var body: some View {
        Group {
            if let identity = identities.first {
                if let form = chosenForm {
                    formHome(identity: identity, form: form)
                        .transition(.opacity)
                } else {
                    AwakeningView(chosenForm: $chosenForm)
                        .transition(.opacity)
                }
            } else {
                // No identity yet — show real onboarding (never auto-seeds fake data)
                OnboardingFlow()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.5), value: identities.isEmpty)
        .preferredColorScheme(.dark)
    }

    // MARK: - Form routing

    @ViewBuilder
    private func formHome(identity: Identity, form: IdentityForm) -> some View {
        let context = modelContext
        let isRest  = DayState.find(for: .now, in: context)?.isRestDay ?? false
        let report  = AnalyticsEngine.compute(identity: identity, context: context)
        let score   = computeScore(domains: identity.domains, date: .now, isRestDay: isRest)
        let nudges  = NudgeEngine.generate(from: report, isRestDay: isRest)

        switch form {
        case .organism:
            OrganismHomeView(
                identity: identity,
                signals:  normalizer.signals,
                score:    score,
                report:   report,
                nudges:   nudges
            )
        case .core, .ritual, .terrain:
            comingSoonPlaceholder(form: form)
        }
    }

    private func comingSoonPlaceholder(form: IdentityForm) -> some View {
        ZStack {
            (Color(hex: "050508") ?? .black).ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: form.icon)
                    .font(.system(size: 48))
                    .foregroundStyle((Color(hex: form.accentHex) ?? .white).opacity(0.5))
                Text("\(form.displayName) is coming soon.")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.5))
                Button("Back to Organism") {
                    IdentityForm.organism.save()
                    chosenForm = .organism
                }
                .foregroundStyle(.white.opacity(0.4))
            }
        }
    }
}
