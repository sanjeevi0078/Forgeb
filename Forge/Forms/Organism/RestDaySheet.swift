import SwiftUI
import SwiftData

/// Bottom sheet for toggling rest day status.
/// Rest day = intentional recovery, not failure.
/// Accessible from the moon button in OrganismHomeView edge controls.
struct RestDaySheet: View {
    let identity: Identity
    let onChanged: () -> Void

    @Environment(\.dismiss)      private var dismiss
    @Environment(\.modelContext) private var context

    private var dayState: DayState? { DayState.find(for: .now, in: context) }
    private var isRestDay: Bool    { dayState?.isRestDay ?? false }

    var body: some View {
        VStack(spacing: 0) {
            // Drag pill
            Capsule()
                .fill(.white.opacity(0.16))
                .frame(width: 36, height: 4)
                .padding(.top, 10)
                .padding(.bottom, 22)

            // Icon + heading
            VStack(spacing: 10) {
                Image(systemName: isRestDay ? "moon.stars.fill" : "moon")
                    .font(.system(size: 38))
                    .foregroundStyle(isRestDay ? Color(hex: "64D2FF")! : .white.opacity(0.4))
                    .animation(.easeInOut(duration: 0.3), value: isRestDay)

                Text(isRestDay ? "Today is a rest day" : "Mark today as a rest day")
                    .font(.title3.bold())
                    .foregroundStyle(.white)

                Text(isRestDay
                     ? "Recovery is part of the process — your organism is in dormant mode."
                     : "Intentional rest is not failure. Your organism will show it as recovery.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.45))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            .padding(.bottom, 32)

            Divider()
                .background(.white.opacity(0.07))
                .padding(.horizontal, 20)
                .padding(.bottom, 24)

            // Toggle row
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Rest Day")
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                    Text("Habits won't count against your score today")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.38))
                }
                Spacer()
                Toggle("", isOn: Binding(
                    get: { isRestDay },
                    set: { setRestDay($0) }
                ))
                .labelsHidden()
                .tint(Color(hex: "64D2FF")!)
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 32)

            Button(action: { dismiss() }) {
                Text("Done")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(.white.opacity(0.10))
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 28)
            .padding(.bottom, 48)
        }
        .frame(maxWidth: .infinity)
        .background((Color(hex: "0A0A0F") ?? .black).ignoresSafeArea())
        .presentationDetents([.height(380)])
        .presentationBackground(Color(hex: "0A0A0F") ?? .black)
        .preferredColorScheme(.dark)
    }

    private func setRestDay(_ on: Bool) {
        if let e = dayState { e.isRestDay = on }
        else { context.insert(DayState(date: .now, isRestDay: on)) }
        try? context.save()
        onChanged()
    }
}
