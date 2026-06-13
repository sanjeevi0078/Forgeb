import SwiftUI
import SwiftData

/// Minimal rescue sheet for a limb actively declining.
/// Shown when the user taps a pulsing (urgent) limb.
/// Surfaces the genuinely most important action:
///   • Manual habit → log it with one tap
///   • Sensor habit → tells you what activity to do (device logs it automatically)
///   • All done today → confirms and explains recovery timeline
struct QuickLogSheet: View {
    let domain: Domain

    @Environment(\.dismiss)      private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(ActiveHealthProvider.self) private var health

    private var col: Color { Color(hex: domain.colorHex) ?? .orange }

    // MARK: - Habit selection

    /// Best incomplete manual habit — user can log this directly.
    private var rescueManualHabit: Habit? {
        domain.habits
            .filter { $0.sensorKey == nil && !$0.isComplete(on: .now) }
            .max { $0.pointWeight < $1.pointWeight }
    }

    /// Best incomplete sensor habit — user needs to do the underlying activity.
    private var rescueSensorHabit: Habit? {
        domain.habits
            .filter { $0.sensorKey != nil && !$0.isComplete(on: .now) }
            .max { $0.pointWeight < $1.pointWeight }
    }

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {
            pill

            domainHeader
                .padding(.horizontal, 24)
                .padding(.top, 4)
                .padding(.bottom, 6)

            Text("One action today keeps this limb alive.")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.36))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.bottom, 20)

            Divider()
                .background(.white.opacity(0.07))
                .padding(.horizontal, 16)

            if let habit = rescueManualHabit {
                manualHabitCard(habit)
                    .padding(.horizontal, 20)
                    .padding(.top, 20)
                    .padding(.bottom, 28)
                logButton(habit)
                    .padding(.horizontal, 20)
            } else if let habit = rescueSensorHabit {
                sensorHabitCard(habit)
                    .padding(.horizontal, 20)
                    .padding(.top, 20)
                    .padding(.bottom, 28)
                sensorCloseButton
                    .padding(.horizontal, 20)
            } else {
                allDoneView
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
            Text("Needs Care")
                .font(.system(size: 9, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.85))
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(Color(hex: "FF9F0A")!.opacity(0.65))
                .clipShape(Capsule())
        }
    }

    private func manualHabitCard(_ habit: Habit) -> some View {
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

    private func sensorHabitCard(_ habit: Habit) -> some View {
        HStack(spacing: 14) {
            Image(systemName: sensorIcon(for: habit.sensorKey))
                .font(.system(size: 20))
                .foregroundStyle(col)
                .frame(width: 34)
            VStack(alignment: .leading, spacing: 4) {
                Text(habit.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Text(sensorSubtitle(for: habit.sensorKey))
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.45))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
        .padding(16)
        .background(col.opacity(0.09))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func sensorIcon(for key: String?) -> String {
        switch key {
        case "workout": return "figure.run"
        case "sleep":   return "moon.zzz.fill"
        case "steps":   return "figure.walk"
        default:        return "sensor.tag.radiowaves.forward"
        }
    }

    private func sensorSubtitle(for key: String?) -> String {
        switch key {
        case "workout": return "Go work out — your Apple Watch will log it automatically."
        case "sleep":   return "Wear your Apple Watch tonight — sleep is tracked automatically."
        case "steps":   return "Keep moving — your device counts steps throughout the day."
        default:        return "Your device tracks this automatically."
        }
    }

    private func logButton(_ habit: Habit) -> some View {
        Button { logHabit(habit) } label: {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 18))
                Text("Log it").font(.headline)
            }
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(col)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private var sensorCloseButton: some View {
        Button { dismiss() } label: {
            Text("Got it")
                .font(.headline)
                .foregroundStyle(.white.opacity(0.7))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .background(.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    private var allDoneView: some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 34))
                .foregroundStyle(col)
            Text("All habits logged today")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.6))
            Text("The limb will recover as consistency builds over the next few days.")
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
