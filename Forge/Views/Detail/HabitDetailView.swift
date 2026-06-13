import SwiftUI

struct HabitDetailView: View {
    let habit: Habit

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if let book = habit.book {
                    BookDetailSection(book: book)
                } else if let lc = habit.leetCodeTrack {
                    LeetCodeDetailSection(track: lc)
                } else {
                    Text("No linked activity.")
                        .foregroundStyle(.white.opacity(0.4))
                        .padding(.top, 40)
                }
            }
            .padding(20)
        }
        .background((Color(hex: "0A0A0F") ?? .black).ignoresSafeArea())
        .navigationTitle(habit.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: Book

struct BookDetailSection: View {
    @Bindable var book: Book

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(book.title)
                .font(.title2.bold())
                .foregroundStyle(.white)

            ProgressView(value: book.activityProgress)
                .tint(Color(hex: "FF9F0A") ?? .orange)
                .scaleEffect(x: 1, y: 2)

            HStack {
                statBox(label: "Current", value: "\(book.currentPage)")
                statBox(label: "Total",   value: "\(book.totalPages)")
                statBox(label: "Daily",   value: "\(book.dailyPageGoal) pg")
            }
        }
        .padding(20)
        .background(.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func statBox(label: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.title3.bold()).foregroundStyle(.white)
            Text(label).font(.caption).foregroundStyle(.white.opacity(0.4))
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: LeetCode

struct LeetCodeDetailSection: View {
    @Bindable var track: LeetCodeTrack

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("LeetCode")
                .font(.title2.bold())
                .foregroundStyle(.white)

            HStack {
                statBox(label: "Solved",  value: "\(track.totalSolved)")
                statBox(label: "Streak",  value: "\(track.streak)d")
                statBox(label: "Daily",   value: "\(track.dailyGoal)")
            }
        }
        .padding(20)
        .background(.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func statBox(label: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.title3.bold()).foregroundStyle(.white)
            Text(label).font(.caption).foregroundStyle(.white.opacity(0.4))
        }
        .frame(maxWidth: .infinity)
    }
}
