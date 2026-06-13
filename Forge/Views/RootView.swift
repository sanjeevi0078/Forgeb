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
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(hex: "050508") ?? .black)
                    .onAppear { Seeder.seedIfNeeded(context: modelContext) }
            }
        }
        .animation(.easeInOut(duration: 0.5), value: chosenForm != nil)
        .preferredColorScheme(.dark)
    }

    // MARK: - Form routing
    //
    // Adding a new Form = add a new case here + a new IdentityFormRenderer conformance.
    // Nothing else changes.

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
            // Stubs — Awakening blocks these, but guard just in case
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
