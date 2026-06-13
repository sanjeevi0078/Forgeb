import SwiftUI

struct HabitRow: View {
    let habit: Habit
    let domainColor: Color
    @Environment(\.modelContext) private var modelContext
    @Environment(ActiveHealthProvider.self) private var health
    @State private var showDetail = false

    private var isComplete:     Bool { habit.isComplete(on: .now) }
    private var hasActivity:    Bool { habit.book != nil || habit.leetCodeTrack != nil }
    private var isSensorBacked: Bool { habit.sensorKey != nil }

    var body: some View {
        HStack(spacing: 14) {

            // ── Left zone: checkbox (manual) or sensor indicator ──────────────
            // This is a completely independent hit target — no parent gesture
            // that could swallow taps and prevent the button from firing.
            if isSensorBacked {
                sensorIndicator
            } else {
                Button(action: toggleComplete) {
                    completionCircle
                }
                .buttonStyle(.plain)
            }

            // ── Right zone: label + optional chevron ─────────────────────────
            // For activity-backed habits the ENTIRE right zone opens the detail
            // sheet. For plain habits it is non-interactive text.
            if hasActivity {
                Button { showDetail = true } label: {
                    HStack(spacing: 0) {
                        labelStack
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.2))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                HStack(spacing: 0) {
                    labelStack
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(.vertical, 6)
        .animation(.easeOut(duration: 0.2), value: isComplete)
        .sheet(isPresented: $showDetail) {
            HabitDetailView(habit: habit)
        }
    }

    // MARK: - Label stack

    private var labelStack: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(habit.name)
                .font(.subheadline)
                .foregroundStyle(isComplete ? .white.opacity(0.4) : .white)
                .strikethrough(isComplete, color: .white.opacity(0.3))

            if isSensorBacked, let sub = sensorSubtitle {
                Text(sub).font(.caption2).foregroundStyle(domainColor.opacity(0.8))
            } else {
                Text("\(habit.pointWeight) pts").font(.caption2).foregroundStyle(.white.opacity(0.25))
            }
        }
    }

    // MARK: - Manual completion circle

    private var completionCircle: some View {
        ZStack {
            Circle()
                .fill(isComplete ? domainColor : .clear)
                .frame(width: 28, height: 28)
            Circle()
                .stroke(isComplete ? domainColor : .white.opacity(0.2), lineWidth: 1.5)
                .frame(width: 28, height: 28)
            if isComplete {
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.black)
            }
        }
    }

    // MARK: - Sensor indicator (no tap action — value is auto-filled)

    private var sensorIndicator: some View {
        ZStack {
            Circle()
                .fill(isComplete ? domainColor : .clear)
                .frame(width: 28, height: 28)
            Circle()
                .stroke(isComplete ? domainColor : domainColor.opacity(0.3), lineWidth: 1.5)
                .frame(width: 28, height: 28)
            Image(systemName: isComplete ? "checkmark" : sensorIcon)
                .font(.system(size: isComplete ? 12 : 10, weight: isComplete ? .bold : .regular))
                .foregroundStyle(isComplete ? .black : domainColor.opacity(0.8))
        }
    }

    private var sensorIcon: String {
        switch habit.sensorKey {
        case "workout": return "figure.run"
        case "sleep":   return "moon.zzz"
        case "steps":   return "figure.walk"
        default:        return "sensor.tag.radiowaves.forward"
        }
    }

    private var sensorSubtitle: String? {
        switch habit.sensorKey {
        case "workout":
            let m = health.cachedWorkoutMinutes
            return m > 0 ? "\(m) min workout today" : "No workout yet"
        case "sleep":
            let h = health.cachedSleepHours
            return h > 0 ? String(format: "%.1f h last night", h) : "No sleep data"
        case "steps":
            let s = health.cachedSteps
            return s > 0 ? "\(s.formatted()) steps today" : "No step data"
        default: return nil
        }
    }

    // MARK: - Toggle completion (manual habits only)

    private func toggleComplete() {
        if isComplete {
            if let log = habit.logs.first(where: {
                Calendar.current.isDate($0.date, inSameDayAs: .now)
            }) {
                habit.logs.removeAll { $0.persistentModelID == log.persistentModelID }
                modelContext.delete(log)
            }
        } else {
            let log = HabitLog()
            habit.logs.append(log)
            modelContext.insert(log)
            habit.activity?.advanceProgress()
        }
        try? modelContext.save()
    }
}
