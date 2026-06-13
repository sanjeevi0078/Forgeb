import SwiftUI
import SwiftData

// MARK: - Draft models (in-memory only, converted to SwiftData on commit)

struct DraftDomain: Identifiable {
    let id = UUID()
    var name: String
    var colorHex: String
    var weight: Int
    var habits: [DraftHabit]
    var included: Bool = true
}

struct DraftHabit: Identifiable {
    let id = UUID()
    var name: String
    var pointWeight: Int
    var sensorKey: String? = nil
}

// MARK: - Template

enum TemplateDomain {
    static let aiResearcherDefaults: [DraftDomain] = [
        DraftDomain(name: "Research", colorHex: "5B8DEF", weight: 20, habits: [
            DraftHabit(name: "Read a research paper", pointWeight: 60),
            DraftHabit(name: "Write research notes",  pointWeight: 40),
        ]),
        DraftDomain(name: "Coding", colorHex: "7B61FF", weight: 20, habits: [
            DraftHabit(name: "Work on project",               pointWeight: 50),
            DraftHabit(name: "Solve 2 LeetCode problems",     pointWeight: 50),
        ]),
        DraftDomain(name: "Learning", colorHex: "BF5AF2", weight: 15, habits: [
            DraftHabit(name: "Watch a lecture",     pointWeight: 50),
            DraftHabit(name: "Implement a concept", pointWeight: 50),
        ]),
        DraftDomain(name: "Fitness", colorHex: "30D158", weight: 15, habits: [
            DraftHabit(name: "Work out 30+ minutes", pointWeight: 70, sensorKey: "workout"),
            DraftHabit(name: "Walk 10k steps",       pointWeight: 30, sensorKey: "steps"),
        ]),
        DraftDomain(name: "Sleep", colorHex: "64D2FF", weight: 10, habits: [
            DraftHabit(name: "Sleep 8 hours", pointWeight: 100, sensorKey: "sleep"),
        ]),
        DraftDomain(name: "Reading", colorHex: "FF9F0A", weight: 10, habits: [
            DraftHabit(name: "Read 30 pages", pointWeight: 100),
        ]),
        DraftDomain(name: "Networking", colorHex: "FF6B35", weight: 10, habits: [
            DraftHabit(name: "Send 2 messages / DMs",  pointWeight: 60),
            DraftHabit(name: "Schedule a coffee chat", pointWeight: 40),
        ]),
    ]
}

// MARK: - OnboardingFlow (root coordinator)

/// Presented by RootView when no Identity exists in SwiftData.
/// Three steps: name the identity → pick domains → set weights.
struct OnboardingFlow: View {
    @Environment(\.modelContext) private var context

    @State private var step: Int = 0
    @State private var identityName: String = ""
    @State private var draftDomains: [DraftDomain] = TemplateDomain.aiResearcherDefaults

    var body: some View {
        ZStack {
            (Color(hex: "0A0A0F") ?? .black).ignoresSafeArea()

            Group {
                switch step {
                case 0:
                    NameStep(name: $identityName, onNext: { step = 1 })
                case 1:
                    DomainStep(domains: $draftDomains,
                               onBack:  { step = 0 },
                               onNext:  { step = 2 })
                default:
                    WeightStep(domains: $draftDomains,
                               onBack:  { step = 1 },
                               onStart: commit)
                }
            }
            .transition(.asymmetric(
                insertion:  .move(edge: .trailing).combined(with: .opacity),
                removal:    .move(edge: .leading).combined(with: .opacity)
            ))
            .id(step)
        }
        .animation(.easeInOut(duration: 0.30), value: step)
        .preferredColorScheme(.dark)
    }

    // MARK: - Commit to SwiftData

    private func commit() {
        let included = draftDomains.filter { $0.included }
        var swiftDomains: [Domain] = []

        for draft in included {
            let domain = Domain(name: draft.name, colorHex: draft.colorHex, weight: draft.weight)
            context.insert(domain)
            for h in draft.habits {
                let habit = Habit(name: h.name, pointWeight: h.pointWeight, sensorKey: h.sensorKey)
                context.insert(habit)
                domain.habits.append(habit)
            }
            swiftDomains.append(domain)
        }

        let finalName = identityName.trimmingCharacters(in: .whitespaces)
        let identity  = Identity(name: finalName.isEmpty ? "My Identity" : finalName,
                                 domains: swiftDomains)
        context.insert(identity)
        try? context.save()
    }
}

// MARK: - Step 1: Name

private struct NameStep: View {
    @Binding var name: String
    let onNext: () -> Void

    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 36) {
                VStack(spacing: 12) {
                    Text("Forge")
                        .font(.system(size: 52, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    Text("What do you want to become?")
                        .font(.title3)
                        .foregroundStyle(.white.opacity(0.50))
                        .multilineTextAlignment(.center)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Become a")
                        .font(.caption.uppercaseSmallCaps())
                        .foregroundStyle(.white.opacity(0.35))
                        .padding(.leading, 4)
                    TextField("researcher, athlete, creator…", text: $name)
                        .font(.title3.bold())
                        .foregroundStyle(.white)
                        .focused($focused)
                        .submitLabel(.next)
                        .onSubmit { if !name.trimmingCharacters(in: .whitespaces).isEmpty { onNext() } }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 14)
                        .background(.white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .padding(.horizontal, 32)
            }

            Spacer()

            VStack(spacing: 12) {
                Button(action: onNext) {
                    Text("Set Up My Domains")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                        .background(name.trimmingCharacters(in: .whitespaces).isEmpty
                                    ? Color.white.opacity(0.18) : Color.white)
                        .foregroundStyle(.black)
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                }
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                .padding(.horizontal, 32)

                Text("You can change this any time.")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.25))
            }
            .padding(.bottom, 52)
        }
        .onAppear { focused = true }
    }
}

// MARK: - Step 2: Domain picker

private struct DomainStep: View {
    @Binding var domains: [DraftDomain]
    let onBack: () -> Void
    let onNext: () -> Void

    @State private var showAddDomain = false
    @State private var newDomainName = ""

    private var includedCount: Int { domains.filter(\.included).count }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.6))
                }
                Spacer()
                Text("Your Domains")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                Color.clear.frame(width: 28)
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 8)

            Text("Toggle the areas you want to track. This is the AI Researcher template — customize it.")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.38))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
                .padding(.bottom, 16)

            ScrollView {
                VStack(spacing: 10) {
                    ForEach($domains) { $domain in
                        DomainToggleRow(domain: $domain)
                    }

                    Button {
                        showAddDomain = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "plus.circle.fill")
                                .foregroundStyle(.white.opacity(0.4))
                            Text("Add custom domain")
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.4))
                            Spacer()
                        }
                        .padding(16)
                        .background(.white.opacity(0.04))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }

            Spacer()

            Button(action: onNext) {
                Text("Set Priorities →")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(includedCount == 0 ? Color.white.opacity(0.18) : Color.white)
                    .foregroundStyle(.black)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
            }
            .disabled(includedCount == 0)
            .padding(.horizontal, 32)
            .padding(.bottom, 52)
        }
        .sheet(isPresented: $showAddDomain) {
            AddCustomDomainSheet { newDomain in
                domains.append(newDomain)
            }
        }
    }
}

private struct DomainToggleRow: View {
    @Binding var domain: DraftDomain

    var body: some View {
        let col = Color(hex: domain.colorHex) ?? .gray
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 3)
                .fill(col.opacity(domain.included ? 1.0 : 0.25))
                .frame(width: 5, height: 44)

            VStack(alignment: .leading, spacing: 3) {
                Text(domain.name)
                    .font(.subheadline.bold())
                    .foregroundStyle(domain.included ? .white : .white.opacity(0.35))
                Text("\(domain.habits.count) habit\(domain.habits.count == 1 ? "" : "s")")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.30))
            }

            Spacer()

            Toggle("", isOn: $domain.included)
                .labelsHidden()
                .tint(col)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.white.opacity(domain.included ? 0.06 : 0.03))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .animation(.spring(duration: 0.2), value: domain.included)
    }
}

// MARK: - Step 3: Weights

private struct WeightStep: View {
    @Binding var domains: [DraftDomain]
    let onBack: () -> Void
    let onStart: () -> Void

    private var included: [Binding<DraftDomain>] {
        $domains.filter { $0.included.wrappedValue }
    }

    private var weightSum: Int {
        domains.filter(\.included).reduce(0) { $0 + $1.weight }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.6))
                }
                Spacer()
                Text("Set Priorities")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                Button("Normalize") { autoNormalize() }
                    .font(.caption.bold())
                    .foregroundStyle(weightSum == 100 ? .white.opacity(0.3) : .orange)
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 8)

            HStack(spacing: 6) {
                Text("Total: \(weightSum)")
                    .font(.caption.bold().monospacedDigit())
                    .foregroundStyle(weightSum == 100 ? .green : .orange)
                Text("/ 100")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.35))
                Spacer()
                Text("Weights affect how much each domain counts toward your identity score.")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.30))
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 180)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)

            ScrollView {
                VStack(spacing: 10) {
                    ForEach($domains) { $domain in
                        if domain.included {
                            WeightSliderRow(domain: $domain)
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }

            Spacer()

            Button(action: onStart) {
                HStack(spacing: 8) {
                    Image(systemName: "leaf.fill")
                    Text("Start Growing")
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(.white)
                .foregroundStyle(.black)
                .clipShape(RoundedRectangle(cornerRadius: 18))
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 52)
        }
    }

    private func autoNormalize() {
        let active  = domains.indices.filter { domains[$0].included }
        let total   = active.reduce(0) { $0 + domains[$1].weight }
        guard total > 0 else { return }
        var running = 0
        for (pos, i) in active.enumerated() {
            if pos < active.count - 1 {
                let scaled = max(1, Int((Double(domains[i].weight) / Double(total) * 100).rounded()))
                domains[i].weight = scaled
                running += scaled
            } else {
                domains[i].weight = max(1, 100 - running)
            }
        }
    }
}

private struct WeightSliderRow: View {
    @Binding var domain: DraftDomain

    var body: some View {
        let col = Color(hex: domain.colorHex) ?? .gray
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Circle().fill(col).frame(width: 8, height: 8)
                Text(domain.name).font(.subheadline.bold()).foregroundStyle(.white)
                Spacer()
                Text("\(domain.weight)%")
                    .font(.subheadline.monospacedDigit()).foregroundStyle(col)
                    .frame(width: 38, alignment: .trailing)
                Stepper("", value: $domain.weight, in: 1...60).labelsHidden()
            }
            Slider(
                value: Binding(
                    get:  { Double(domain.weight) },
                    set:  { domain.weight = max(1, Int($0.rounded())) }
                ),
                in: 1...60, step: 1
            )
            .tint(col)
        }
        .padding(16)
        .background(.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - Add custom domain sheet (during onboarding)

private struct AddCustomDomainSheet: View {
    let onAdd: (DraftDomain) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name     = ""
    @State private var colorHex = "5B8DEF"
    @State private var weight   = 10

    private let palette = [
        "5B8DEF", "7B61FF", "30D158", "FF9F0A",
        "FF375F", "64D2FF", "BF5AF2", "FF6B35",
        "34C759", "FFD60A",
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    section("Domain Name") {
                        TextField("e.g. Mindfulness, Writing…", text: $name)
                            .foregroundStyle(.white)
                            .inputCard()
                    }
                    section("Color") {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 5), spacing: 10) {
                            ForEach(palette, id: \.self) { hex in
                                Circle()
                                    .fill(Color(hex: hex) ?? .gray)
                                    .frame(width: 40, height: 40)
                                    .overlay(Circle().stroke(.white, lineWidth: colorHex == hex ? 2.5 : 0))
                                    .scaleEffect(colorHex == hex ? 1.1 : 1.0)
                                    .animation(.spring(duration: 0.2), value: colorHex)
                                    .onTapGesture { colorHex = hex }
                            }
                        }
                    }
                    section("Identity Weight") {
                        HStack {
                            Text("\(weight)%")
                                .font(.title2.bold().monospacedDigit())
                                .foregroundStyle(.white)
                                .frame(width: 60, alignment: .leading)
                            Spacer()
                            Stepper("", value: $weight, in: 1...60).labelsHidden()
                        }
                        .inputCard()
                    }
                }
                .padding(20)
            }
            .background((Color(hex: "0A0A0F") ?? .black).ignoresSafeArea())
            .navigationTitle("Custom Domain")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.foregroundStyle(.white.opacity(0.6))
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        onAdd(DraftDomain(name: name, colorHex: colorHex, weight: weight, habits: []))
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(name.isEmpty ? .white.opacity(0.3) : .white)
                    .disabled(name.isEmpty)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func section<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(label).font(.caption.uppercaseSmallCaps()).foregroundStyle(.white.opacity(0.4))
            content()
        }
    }
}

private extension View {
    func inputCard() -> some View {
        self
            .padding(.horizontal, 16).padding(.vertical, 12)
            .background(.white.opacity(0.07))
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
