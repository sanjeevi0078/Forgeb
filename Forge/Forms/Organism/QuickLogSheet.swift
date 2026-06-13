import SwiftUI
import SwiftData

/// Minimal one-tap rescue sheet for a limb that's actively declining.
/// Shown when the user taps a pulsing (urgent) limb.
/// Single primary action: log the highest-value incomplete manual habit.
/// After logging, the sheet dismisses → normalizer refreshes → limb recovers.
struct QuickLogSheet: View {
    let domain: Domain

    @Environment(\.dismiss)      private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(ActiveHealthProvider.self) private var health

    private var col: Color { Color(hex: domain.colorHex) ?? .orange }

    /// Highest-value manual habit not yet done today — the one logging rescues.
    private var rescueHabit: Habit? {
        domain.habits
            .filter { $0.sensorKey == nil && !$0.isComplete(on: .now) }
            .max { $0.pointWeight < $1.pointWeight }
    }

    var body: some View {
        VStack(spacing: 0) {
            pill

            domainHeader
                .padding(.horizontal, 24)
                .padding(.top, 4)
                .padding(.bottom, 6)

            Text("Logging today keeps this limb alive.")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.36))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.bottom, 20)

            Divider()
                .background(.white.opacity(0.07))
                .padding(.horizontal, 16)

            if let habit = rescueHabit {
                habitCard(habit)
                    .padding(.horizontal, 20)
                    .padding(.top, 20)
                    .padding(.bottom, 28)

                logButton(habit)
                    .padding(.horizontal, 20)
            } else {
                alreadyDoneView
                    .padding(32)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity)
        .background((Color(hex: "0A0A0F") ?? .black).ignoresSafeArea())
        .presentationDetents([.height(300)])
        .presentationBackground(Color(hex: "0A0A0F") ?? .black)
        .preferredColorScheme(.dark)
    }

    // MARK: - Sub-views

    private var pill: some View {
        Capsule()
            .fill(.white.opacity(0.16))
            .frame(width: 36, height: 4)
            .padding(.top, 10)
            .padding(.bottom, 18)
    }

    private var domainHeader: some View {
        HStack(spacing: 10) {
            Circle().fill(col).frame(width: 10, height: 10)
            Text(domain.name)
                .font(.title3.bold())
                .foregroundStyle(.white)
            Spacer()
            Text("AT RISK")
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color(hex: "FF3B30")!.opacity(0.80))
                .clipShape(Capsule())
        }
    }

    private func habitCard(_ habit: Habit) -> some View {
        HStack(spacing: 14) {
            Circle()
                .stroke(col.opacity(0.55), lineWidth: 1.5)
                .frame(width: 26, height: 26)

            VStack(alignment: .leading, spacing: 3) {
                Text(habit.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Text("\(habit.pointWeight) pts")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.35))
            }
            Spacer()
        }
        .padding(16)
        .background(col.opacity(0.09))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func logButton(_ habit: Habit) -> some View {
        Button {
            logHabit(habit)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 18))
                Text("Log it")
                    .font(.headline)
            }
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(col)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private var alreadyDoneView: some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 34))
                .foregroundStyle(col)
            Text("All habits logged today")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.6))
            Text("The limb will recover over the next few days.")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.32))
                .multilineTextAlignment(.center)
        }
    }

    // MARK: - Action

    private func logHabit(_ habit: Habit) {
        let log = HabitLog()
        habit.logs.append(log)
        modelContext.insert(log)
        habit.activity?.advanceProgress()
        try? modelContext.save()
        dismiss()
    }
}
