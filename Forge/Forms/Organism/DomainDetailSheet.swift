import SwiftUI

/// Slides up when a limb is tapped. Shows the domain's habits with checkboxes.
/// Reuses the existing HabitRow — completion toggles reflect in the organism in real-time.
struct DomainDetailSheet: View {
    let domain: Domain
    @Environment(\.dismiss) private var dismiss

    private var col: Color { Color(hex: domain.colorHex) ?? .gray }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 0) {
                // Domain header
                HStack(spacing: 10) {
                    Circle().fill(col).frame(width: 10, height: 10)
                    Text(domain.name)
                        .font(.title2.bold())
                        .foregroundStyle(.white)
                    Spacer()
                }
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, 6)

                Text(habitSummary)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.4))
                    .padding(.horizontal, 24)
                    .padding(.bottom, 20)

                Rectangle()
                    .fill(col.opacity(0.15))
                    .frame(height: 1)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)

                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(domain.habits, id: \.persistentModelID) { habit in
                            HabitRow(habit: habit, domainColor: col)
                                .padding(.horizontal, 20)
                        }
                    }
                    .padding(.bottom, 32)
                }
            }
            .background((Color(hex: "0A0A0F") ?? .black).ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(.white.opacity(0.7))
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(Color(hex: "0A0A0F") ?? .black)
        .preferredColorScheme(.dark)
    }

    private var habitSummary: String {
        let done  = domain.habits.filter { $0.isComplete(on: .now) }.count
        let total = domain.habits.count
        if done == total && total > 0 { return "All done — this limb is thriving." }
        if done == 0 { return "\(total) habit\(total == 1 ? "" : "s") remaining today" }
        return "\(done) of \(total) complete"
    }
}
