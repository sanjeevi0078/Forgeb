import SwiftUI
import SwiftData

// MARK: - IdentityTabView

struct IdentityTabView: View {
    let identity: Identity
    @Environment(\.modelContext)       private var context
    @Environment(SignalNormalizer.self) private var normalizer

    @State private var showAddDomain    = false
    @State private var showRebalance    = false
    @State private var showDemoAlert    = false
    @State private var showClearAlert   = false

    private var weightSum: Int { identity.domains.reduce(0) { $0 + $1.weight } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if weightSum != 100 {
                        weightBanner
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                    ForEach(identity.domains, id: \.persistentModelID) { domain in
                        NavigationLink {
                            DomainEditView(domain: domain, identity: identity)
                        } label: {
                            DomainCard(domain: domain)
                        }
                        .buttonStyle(.plain)
                    }

                    developerSection
                        .padding(.top, 16)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .animation(.spring(duration: 0.35), value: identity.domains.count)
            }
            .background((Color(hex: "0A0A0F") ?? .black).ignoresSafeArea())
            .navigationTitle(identity.name)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAddDomain = true } label: {
                        Image(systemName: "plus")
                            .fontWeight(.semibold)
                            .foregroundStyle(.white)
                    }
                }
            }
        }
        .sheet(isPresented: $showAddDomain) {
            AddDomainSheet(identity: identity) {
                Task { await normalizer.refresh(domains: identity.domains) }
            }
        }
        .sheet(isPresented: $showRebalance) {
            RebalanceSheet(identity: identity)
        }
        .alert("Load Demo Data?", isPresented: $showDemoAlert) {
            Button("Load Demo", role: .destructive) { loadDemo() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This replaces your current identity with the AI Researcher demo, including 30 days of history. Your real data will be deleted.")
        }
        .alert("Clear All Data?", isPresented: $showClearAlert) {
            Button("Clear", role: .destructive) { clearAll() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This deletes everything and returns to the onboarding screen.")
        }
    }

    // MARK: - Developer section

    private var developerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "hammer.fill")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.25))
                Text("Developer")
                    .font(.caption.uppercaseSmallCaps())
                    .foregroundStyle(.white.opacity(0.25))
            }

            Button { showDemoAlert = true } label: {
                HStack(spacing: 10) {
                    Image(systemName: "flask.fill").foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Load Demo Data").font(.subheadline).foregroundStyle(.white)
                        Text("AI Researcher + 30 days of history")
                            .font(.caption2).foregroundStyle(.white.opacity(0.35))
                    }
                    Spacer()
                }
                .padding(14)
                .background(.orange.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)

            Button { showClearAlert = true } label: {
                HStack(spacing: 10) {
                    Image(systemName: "trash").foregroundStyle(.red.opacity(0.7))
                    Text("Clear All Data").font(.subheadline).foregroundStyle(.red.opacity(0.7))
                    Spacer()
                }
                .padding(14)
                .background(.red.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Developer actions

    private func loadDemo() {
        DemoDataLoader.load(context: context)
        Task { await normalizer.refresh(domains: identity.domains) }
    }

    private func clearAll() {
        DemoDataLoader.clearAll(context: context)
    }

    // MARK: - Weight banner

    private var weightBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("Weights sum to \(weightSum) of 100")
                    .font(.caption.bold()).foregroundStyle(.white)
                Text("Tap to rebalance so scores stay accurate.")
                    .font(.caption2).foregroundStyle(.white.opacity(0.5))
            }
            Spacer()
            Button("Rebalance") { showRebalance = true }
                .font(.caption.bold())
                .foregroundStyle(.orange)
        }
        .padding(12)
        .background(.orange.opacity(0.1))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(.orange.opacity(0.25), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - Domain card

struct DomainCard: View {
    let domain: Domain

    var body: some View {
        HStack(spacing: 16) {
            RoundedRectangle(cornerRadius: 4)
                .fill(Color(hex: domain.colorHex) ?? .gray)
                .frame(width: 6, height: 56)
            VStack(alignment: .leading, spacing: 5) {
                Text(domain.name).font(.headline).foregroundStyle(.white)
                Text("\(domain.weight)% of identity · \(domain.habits.count) habits")
                    .font(.caption).foregroundStyle(.white.opacity(0.4))
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption).foregroundStyle(.white.opacity(0.2))
        }
        .padding(16)
        .background(.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

// MARK: - DomainEditView

struct DomainEditView: View {
    @Bindable var domain: Domain
    let identity: Identity
    @Environment(\.modelContext)       private var context
    @Environment(\.dismiss)            private var dismiss
    @Environment(SignalNormalizer.self) private var normalizer

    @State private var showAddHabit   = false
    @State private var showDeleteAlert = false

    private var weightSum: Int { identity.domains.reduce(0) { $0 + $1.weight } }

    private let palette = [
        "5B8DEF", "7B61FF", "30D158", "FF9F0A",
        "FF375F", "64D2FF", "BF5AF2", "FF6B35",
        "34C759", "FFD60A",
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {

                // ── Name ──────────────────────────────────────────────────────
                section(label: "Name") {
                    TextField("Domain name", text: $domain.name)
                        .foregroundStyle(.white)
                        .inputCard()
                }

                // ── Color ─────────────────────────────────────────────────────
                section(label: "Color") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 5), spacing: 10) {
                        ForEach(palette, id: \.self) { hex in
                            Circle()
                                .fill(Color(hex: hex) ?? .gray)
                                .frame(width: 40, height: 40)
                                .overlay(Circle().stroke(.white, lineWidth: domain.colorHex == hex ? 2.5 : 0))
                                .scaleEffect(domain.colorHex == hex ? 1.1 : 1.0)
                                .animation(.spring(duration: 0.2), value: domain.colorHex)
                                .onTapGesture { domain.colorHex = hex }
                        }
                    }
                }

                // ── Weight ────────────────────────────────────────────────────
                section(label: "Identity Weight") {
                    VStack(spacing: 8) {
                        HStack {
                            Text("\(domain.weight)%")
                                .font(.title2.bold().monospacedDigit())
                                .foregroundStyle(.white)
                                .frame(width: 60, alignment: .leading)
                            Spacer()
                            Stepper("", value: $domain.weight, in: 1...100).labelsHidden()
                        }
                        .inputCard()

                        if weightSum != 100 {
                            HStack(spacing: 6) {
                                Image(systemName: "exclamationmark.circle")
                                    .font(.caption2).foregroundStyle(.orange)
                                Text("All domain weights sum to \(weightSum) — go to Identity tab to rebalance")
                                    .font(.caption2).foregroundStyle(.orange.opacity(0.8))
                            }
                        }
                    }
                }

                // ── Habits ────────────────────────────────────────────────────
                section(label: "Habits") {
                    VStack(spacing: 0) {
                        ForEach(domain.habits, id: \.persistentModelID) { habit in
                            habitRow(habit)
                            if habit.persistentModelID != domain.habits.last?.persistentModelID {
                                Divider().background(.white.opacity(0.06))
                            }
                        }
                        Divider().background(.white.opacity(0.06))
                        Button {
                            showAddHabit = true
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "plus.circle.fill")
                                    .foregroundStyle(Color(hex: domain.colorHex) ?? .gray)
                                Text("Add Habit")
                                    .font(.subheadline)
                                    .foregroundStyle(Color(hex: domain.colorHex) ?? .gray)
                                Spacer()
                            }
                            .padding(.horizontal, 16).padding(.vertical, 12)
                        }
                    }
                    .background(.white.opacity(0.07))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }

                // ── Delete domain ─────────────────────────────────────────────
                Button(role: .destructive) {
                    showDeleteAlert = true
                } label: {
                    Label("Delete Domain", systemImage: "trash")
                        .font(.subheadline)
                        .foregroundStyle(.red.opacity(0.8))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(.red.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }

            }
            .padding(20)
        }
        .background((Color(hex: "0A0A0F") ?? .black).ignoresSafeArea())
        .navigationTitle(domain.name.isEmpty ? "Domain" : domain.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    try? context.save()
                    Task { await normalizer.refresh(domains: identity.domains) }
                    dismiss()
                }
                .foregroundStyle(.white)
            }
        }
        .sheet(isPresented: $showAddHabit) {
            AddHabitSheet(domain: domain) {
                Task { await normalizer.refresh(domains: identity.domains) }
            }
        }
        .alert("Delete \"\(domain.name)\"?", isPresented: $showDeleteAlert) {
            Button("Delete", role: .destructive) { deleteDomain() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This removes all habits and logs in this domain. This cannot be undone.")
        }
    }

    // MARK: - Habit row (with weight stepper + delete)

    private func habitRow(_ habit: Habit) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(habit.name)
                    .font(.subheadline).foregroundStyle(.white)
                habitSubtitle(habit)
            }
            Spacer()
            // Weight stepper
            HStack(spacing: 6) {
                Button { if habit.pointWeight > 1 { habit.pointWeight -= 10 } } label: {
                    Image(systemName: "minus.circle").foregroundStyle(.white.opacity(0.4))
                }
                Text("\(habit.pointWeight)")
                    .font(.caption.monospacedDigit()).foregroundStyle(.white.opacity(0.6))
                    .frame(minWidth: 28)
                Button { habit.pointWeight = min(200, habit.pointWeight + 10) } label: {
                    Image(systemName: "plus.circle").foregroundStyle(.white.opacity(0.4))
                }
            }
            // Delete
            Button {
                withAnimation { deleteHabit(habit) }
            } label: {
                Image(systemName: "trash").font(.caption).foregroundStyle(.red.opacity(0.5))
            }
            .padding(.leading, 4)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
    }

    @ViewBuilder
    private func habitSubtitle(_ habit: Habit) -> some View {
        if let book = habit.book {
            Text("📖 \(book.title) · \(Int(book.activityProgress * 100))%")
                .font(.caption2).foregroundStyle(.white.opacity(0.4))
        } else if let lc = habit.leetCodeTrack {
            Text("💻 LeetCode · \(lc.totalSolved) solved")
                .font(.caption2).foregroundStyle(.white.opacity(0.4))
        } else {
            Text("\(habit.pointWeight) pts")
                .font(.caption2).foregroundStyle(.white.opacity(0.4))
        }
    }

    // MARK: - Mutations

    private func deleteHabit(_ habit: Habit) {
        domain.habits.removeAll { $0.persistentModelID == habit.persistentModelID }
        context.delete(habit)
        try? context.save()
    }

    private func deleteDomain() {
        identity.domains.removeAll { $0.persistentModelID == domain.persistentModelID }
        context.delete(domain)
        try? context.save()
        Task { await normalizer.refresh(domains: identity.domains) }
        dismiss()
    }

    // MARK: - Section helper

    private func section<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(label).font(.caption.uppercaseSmallCaps()).foregroundStyle(.white.opacity(0.4))
            content()
        }
    }
}

// MARK: - AddDomainSheet

struct AddDomainSheet: View {
    let identity: Identity
    let onAdded: () -> Void
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss)      private var dismiss

    @State private var name     = ""
    @State private var colorHex = "5B8DEF"
    @State private var weight   = 10
    @State private var included: Set<UUID> = []

    private let palette = [
        "5B8DEF", "7B61FF", "30D158", "FF9F0A",
        "FF375F", "64D2FF", "BF5AF2", "FF6B35",
        "34C759", "FFD60A",
    ]

    private var suggestions: [Recommendation] {
        guard name.count >= 2 else { return [] }
        return RecommendationLibrary.suggestions(for: name)
    }

    private var weightSum: Int { identity.domains.reduce(0) { $0 + $1.weight } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {

                    section(label: "Domain Name") {
                        TextField("e.g. Networking, Learning, Health", text: $name)
                            .foregroundStyle(.white)
                            .inputCard()
                    }

                    section(label: "Color") {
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

                    section(label: "Identity Weight") {
                        HStack {
                            Text("\(weight)%")
                                .font(.title2.bold().monospacedDigit()).foregroundStyle(.white)
                                .frame(width: 60, alignment: .leading)
                            Spacer()
                            Stepper("", value: $weight, in: 1...100).labelsHidden()
                        }
                        .inputCard()
                        Text("Current total: \(weightSum)% + \(weight)% = \(weightSum + weight)%")
                            .font(.caption2).foregroundStyle(.white.opacity(0.35))
                    }

                    // Habit suggestions (appear once name is typed)
                    if !suggestions.isEmpty {
                        section(label: "Suggested Habits") {
                            VStack(spacing: 10) {
                                ForEach(suggestions) { rec in
                                    RecommendationCard(
                                        rec: rec,
                                        isSelected: included.contains(rec.id)
                                    ) {
                                        withAnimation(.spring(duration: 0.2)) {
                                            if included.contains(rec.id) { included.remove(rec.id) }
                                            else { included.insert(rec.id) }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(20)
                .animation(.spring(duration: 0.3), value: suggestions.count)
            }
            .background((Color(hex: "0A0A0F") ?? .black).ignoresSafeArea())
            .navigationTitle("Add Domain")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.foregroundStyle(.white.opacity(0.6))
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { commitDomain() }
                        .fontWeight(.semibold)
                        .foregroundStyle(name.isEmpty ? .white.opacity(0.3) : .white)
                        .disabled(name.isEmpty)
                }
            }
        }
    }

    private func commitDomain() {
        let domain = Domain(name: name, colorHex: colorHex, weight: weight)
        context.insert(domain)
        identity.domains.append(domain)

        // Insert the selected suggested habits
        let accepted = suggestions.filter { included.contains($0.id) }
        for rec in accepted {
            let habit = Habit(name: rec.habitName, pointWeight: rec.suggestedWeight)
            switch rec.activityKind {
            case .manual: break
            case .book(let title, let pages, let daily):
                let book = Book(title: title, totalPages: pages, currentPage: 0, dailyPageGoal: daily)
                habit.book = book
                context.insert(book)
            case .leetCode(let goal):
                let lc = LeetCodeTrack(totalSolved: 0, dailyGoal: goal, streak: 0)
                habit.leetCodeTrack = lc
                context.insert(lc)
            }
            context.insert(habit)
            domain.habits.append(habit)
        }

        try? context.save()
        onAdded()
        dismiss()
    }

    private func section<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(label).font(.caption.uppercaseSmallCaps()).foregroundStyle(.white.opacity(0.4))
            content()
        }
    }
}

// MARK: - AddHabitSheet

struct AddHabitSheet: View {
    let domain: Domain
    let onAdded: () -> Void
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss)      private var dismiss

    @State private var name          = ""
    @State private var weight        = 50
    @State private var activityType  = ActivityType.none
    @State private var bookTitle     = ""
    @State private var bookPages     = 300
    @State private var bookDailyGoal = 20
    @State private var lcDailyGoal   = 2
    @State private var filledFromRec: Recommendation?

    enum ActivityType: String, CaseIterable {
        case none     = "None"
        case book     = "Book"
        case leetCode = "LeetCode"
    }

    private var suggestions: [Recommendation] {
        RecommendationLibrary.suggestions(for: domain.name)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {

                    // ── Suggestions strip ─────────────────────────────────────
                    if !suggestions.isEmpty {
                        section(label: "Suggestions for \(domain.name)") {
                            VStack(spacing: 10) {
                                ForEach(suggestions) { rec in
                                    RecommendationCard(
                                        rec: rec,
                                        isSelected: filledFromRec?.id == rec.id
                                    ) {
                                        fillFrom(rec)
                                    }
                                }
                            }
                        }
                    }

                    // ── Custom entry ──────────────────────────────────────────
                    section(label: "Or Customise") {
                        TextField("Habit name", text: $name)
                            .foregroundStyle(.white)
                            .inputCard()
                    }

                    section(label: "Point Weight") {
                        HStack {
                            Text("\(weight)")
                                .font(.title2.bold().monospacedDigit()).foregroundStyle(.white)
                                .frame(width: 50, alignment: .leading)
                            Spacer()
                            Stepper("", value: $weight, in: 1...200).labelsHidden()
                        }
                        .inputCard()
                    }

                    section(label: "Activity Type") {
                        Picker("", selection: $activityType) {
                            ForEach(ActivityType.allCases, id: \.self) { t in
                                Text(t.rawValue).tag(t)
                            }
                        }
                        .pickerStyle(.segmented)
                        .colorScheme(.dark)
                    }

                    if activityType == .book {
                        bookFields
                    } else if activityType == .leetCode {
                        lcFields
                    }
                }
                .padding(20)
                .animation(.spring(duration: 0.25), value: activityType)
            }
            .background((Color(hex: "0A0A0F") ?? .black).ignoresSafeArea())
            .navigationTitle("Add Habit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.foregroundStyle(.white.opacity(0.6))
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { commitHabit() }
                        .fontWeight(.semibold)
                        .foregroundStyle(name.isEmpty ? .white.opacity(0.3) : .white)
                        .disabled(name.isEmpty)
                }
            }
        }
    }

    // MARK: - Activity detail fields

    private var bookFields: some View {
        VStack(spacing: 14) {
            section(label: "Book Title") {
                TextField("Title", text: $bookTitle)
                    .foregroundStyle(.white)
                    .inputCard()
            }
            HStack(spacing: 14) {
                section(label: "Total Pages") {
                    TextField("300", value: $bookPages, format: .number)
                        .keyboardType(.numberPad).foregroundStyle(.white).inputCard()
                }
                section(label: "Daily Goal (pages)") {
                    TextField("20", value: $bookDailyGoal, format: .number)
                        .keyboardType(.numberPad).foregroundStyle(.white).inputCard()
                }
            }
        }
    }

    private var lcFields: some View {
        section(label: "Daily Problem Goal") {
            HStack {
                Text("\(lcDailyGoal) problems/day")
                    .font(.subheadline).foregroundStyle(.white)
                Spacer()
                Stepper("", value: $lcDailyGoal, in: 1...10).labelsHidden()
            }
            .inputCard()
        }
    }

    // MARK: - Fill from recommendation

    private func fillFrom(_ rec: Recommendation) {
        withAnimation(.spring(duration: 0.2)) {
            filledFromRec = rec
            name   = rec.habitName
            weight = rec.suggestedWeight
            switch rec.activityKind {
            case .manual:
                activityType = .none
            case .book(let title, let pages, let daily):
                activityType  = .book
                bookTitle     = title
                bookPages     = pages
                bookDailyGoal = daily
            case .leetCode(let goal):
                activityType = .leetCode
                lcDailyGoal  = goal
            }
        }
    }

    // MARK: - Commit

    private func commitHabit() {
        let habit = Habit(name: name, pointWeight: weight)
        switch activityType {
        case .none: break
        case .book:
            let b = Book(title: bookTitle.isEmpty ? "Book" : bookTitle,
                         totalPages: max(1, bookPages), currentPage: 0, dailyPageGoal: max(1, bookDailyGoal))
            habit.book = b
            context.insert(b)
        case .leetCode:
            let lc = LeetCodeTrack(totalSolved: 0, dailyGoal: lcDailyGoal, streak: 0)
            habit.leetCodeTrack = lc
            context.insert(lc)
        }
        context.insert(habit)
        domain.habits.append(habit)
        try? context.save()
        onAdded()
        dismiss()
    }

    private func section<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(label).font(.caption.uppercaseSmallCaps()).foregroundStyle(.white.opacity(0.4))
            content()
        }
    }
}

// MARK: - RebalanceSheet

struct RebalanceSheet: View {
    let identity: Identity
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss)      private var dismiss

    private var weightSum: Int { identity.domains.reduce(0) { $0 + $1.weight } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Summary header
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Total: \(weightSum) / 100")
                                .font(.title3.bold())
                                .foregroundStyle(weightSum == 100 ? .green : .orange)
                            Text("Adjust sliders or use Auto-Normalize")
                                .font(.caption).foregroundStyle(.white.opacity(0.4))
                        }
                        Spacer()
                        Button("Auto-Normalize") { autoNormalize() }
                            .font(.subheadline.bold())
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background((weightSum == 100 ? Color.green : Color.orange).opacity(0.15))
                            .foregroundStyle(weightSum == 100 ? .green : .orange)
                            .clipShape(Capsule())
                    }
                    .padding(16)
                    .background(.white.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    ForEach(identity.domains, id: \.persistentModelID) { domain in
                        domainSliderRow(domain)
                    }
                }
                .padding(20)
            }
            .background((Color(hex: "0A0A0F") ?? .black).ignoresSafeArea())
            .navigationTitle("Rebalance Weights")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        try? context.save()
                        dismiss()
                    }
                    .foregroundStyle(.white)
                }
            }
        }
    }

    private func domainSliderRow(_ domain: Domain) -> some View {
        let col = Color(hex: domain.colorHex) ?? .gray
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Circle().fill(col).frame(width: 8, height: 8)
                Text(domain.name).font(.subheadline.bold()).foregroundStyle(.white)
                Spacer()
                Text("\(domain.weight)%")
                    .font(.subheadline.monospacedDigit()).foregroundStyle(col)
                    .frame(width: 38, alignment: .trailing)
            }
            Slider(
                value: Binding(
                    get: { Double(domain.weight) },
                    set: { domain.weight = max(1, Int($0.rounded())) }
                ),
                in: 1...60,
                step: 1
            )
            .tint(col)
        }
        .padding(16)
        .background(.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func autoNormalize() {
        let total = identity.domains.reduce(0) { $0 + $1.weight }
        guard total > 0 else { return }
        var runningTotal = 0
        for (i, domain) in identity.domains.enumerated() {
            if i < identity.domains.count - 1 {
                let scaled = Int((Double(domain.weight) / Double(total) * 100).rounded())
                domain.weight  = max(1, scaled)
                runningTotal  += domain.weight
            } else {
                // Give remainder to last domain so sum is exactly 100
                domain.weight = max(1, 100 - runningTotal)
            }
        }
    }
}

// MARK: - RecommendationCard

struct RecommendationCard: View {
    let rec: Recommendation
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(rec.habitName).font(.subheadline.bold()).foregroundStyle(.white)
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.caption).foregroundStyle(.green)
                        }
                    }
                    Text(rec.habitDescription)
                        .font(.caption).foregroundStyle(.white.opacity(0.55))
                    Text(rec.rationale)
                        .font(.caption2).foregroundStyle(.white.opacity(0.35))
                        .italic()
                }
                Spacer()
                VStack(spacing: 3) {
                    Text("\(rec.suggestedWeight)")
                        .font(.title3.bold().monospacedDigit())
                        .foregroundStyle(isSelected ? .green : .white.opacity(0.6))
                    Text("pts").font(.caption2).foregroundStyle(.white.opacity(0.3))
                }
            }
            .padding(14)
            .background(isSelected ? .green.opacity(0.08) : .white.opacity(0.05))
            .overlay(RoundedRectangle(cornerRadius: 14)
                .stroke(isSelected ? .green.opacity(0.3) : .white.opacity(0.08), lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .animation(.spring(duration: 0.2), value: isSelected)
    }
}

// MARK: - View modifier helpers

private extension View {
    func inputCard() -> some View {
        self
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.white.opacity(0.07))
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
