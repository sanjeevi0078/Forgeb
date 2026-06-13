import Foundation
import SwiftData

enum Seeder {
    private static let key = "forge.seeded.v5"

    // Per-habit completion rates designed to produce a LEGIBLE range of vitalities:
    //   Research / Coding  → thriving  (>0.80 consistency)
    //   Learning / Fitness → mid       (~0.50)
    //   Reading            → neglected (<0.20, clearly withered)
    //   Networking         → neglected (<0.15, clearly withered)
    //   Sleep              → sensor-driven (MockHealthProvider)
    private static let habitProb: [String: Double] = [
        "Read a research paper":         0.88,
        "Write research notes":          0.82,
        "Watch a lecture":               0.52,
        "Implement a concept":           0.48,
        "Solve 2 LeetCode problems":     0.86,
        "Work on AI project":            0.80,
        "Read Deep Learning (30 pages)": 0.16,  // neglected — dashed withered limb
        "Send 2 cold emails / DMs":      0.13,  // neglected — dashed withered limb
        "Schedule a coffee chat":        0.10,  // neglected — dashed withered limb
    ]

    @MainActor
    static func seedIfNeeded(context: ModelContext) {
        guard !UserDefaults.standard.bool(forKey: key) else { return }

        // ── Domains (weights sum to 100) ──────────────────────────────────────
        let research    = Domain(name: "Research",    colorHex: "5B8DEF", weight: 20)
        let learning    = Domain(name: "Learning",    colorHex: "BF5AF2", weight: 15)
        let coding      = Domain(name: "Coding",      colorHex: "7B61FF", weight: 20)
        let reading     = Domain(name: "Reading",     colorHex: "FF9F0A", weight: 10)
        let fitness     = Domain(name: "Fitness",     colorHex: "30D158", weight: 15)
        let sleep       = Domain(name: "Sleep",       colorHex: "64D2FF", weight: 10)
        let networking  = Domain(name: "Networking",  colorHex: "FF6B35", weight: 10)

        // ── Research habits ───────────────────────────────────────────────────
        let paper   = Habit(name: "Read a research paper",   pointWeight: 60)
        let notes   = Habit(name: "Write research notes",    pointWeight: 40)
        research.habits = [paper, notes]

        // ── Learning habits ───────────────────────────────────────────────────
        let lecture = Habit(name: "Watch a lecture",         pointWeight: 50)
        let impl    = Habit(name: "Implement a concept",     pointWeight: 50)
        learning.habits = [lecture, impl]

        // ── Coding habits ─────────────────────────────────────────────────────
        let lcTrack = LeetCodeTrack(totalSolved: 0, dailyGoal: 2, streak: 0)
        let lc      = Habit(name: "Solve 2 LeetCode problems", pointWeight: 50)
        lc.leetCodeTrack = lcTrack
        let project = Habit(name: "Work on AI project",       pointWeight: 50)
        coding.habits = [lc, project]

        // ── Reading habits ────────────────────────────────────────────────────
        let dlBook    = Book(title: "Deep Learning", totalPages: 800,
                             currentPage: 0, dailyPageGoal: 30)
        let bookHabit = Habit(name: "Read Deep Learning (30 pages)", pointWeight: 100)
        bookHabit.book = dlBook
        reading.habits = [bookHabit]

        // ── Fitness habits ────────────────────────────────────────────────────
        let workout = Habit(name: "Work out 30+ minutes", pointWeight: 70, sensorKey: "workout")
        let steps   = Habit(name: "Walk 10k steps",       pointWeight: 30, sensorKey: "steps")
        fitness.habits = [workout, steps]

        // ── Sleep habits ──────────────────────────────────────────────────────
        let sleepHabit = Habit(name: "Sleep 8 hours", pointWeight: 100, sensorKey: "sleep")
        sleep.habits = [sleepHabit]

        // ── Networking habits ─────────────────────────────────────────────────
        let email = Habit(name: "Send 2 cold emails / DMs", pointWeight: 60)
        let coffee = Habit(name: "Schedule a coffee chat",  pointWeight: 40)
        networking.habits = [email, coffee]

        let allDomains = [research, learning, coding, reading, fitness, sleep, networking]
        let identity   = Identity(name: "AI Researcher", domains: allDomains)

        for d in allDomains { context.insert(d) }
        for h in [paper, notes, lecture, impl, lc, project,
                  bookHabit, workout, steps, sleepHabit, email, coffee] {
            context.insert(h)
        }
        context.insert(lcTrack); context.insert(dlBook); context.insert(identity)

        // ── 30 days of historical logs ────────────────────────────────────────
        seedHistory(
            manualHabits: [paper, notes, lecture, impl, lc, project, bookHabit, email, coffee],
            sensorHabits: [
                (workout,   "workout"),
                (steps,     "steps"),
                (sleepHabit,"sleep"),
            ],
            context: context
        )

        try? context.save()
        UserDefaults.standard.set(true, forKey: key)
    }

    // MARK: - Historical log generation

    @MainActor
    private static func seedHistory(
        manualHabits: [Habit],
        sensorHabits: [(Habit, String)],
        context: ModelContext
    ) {
        let provider = MockHealthProvider()
        let history  = provider.synchronousHistory(days: 30)
        let cal      = Calendar.current

        for record in history {
            for (habit, key) in sensorHabits {
                let done: Bool
                switch key {
                case "workout": done = record.workoutMinutes > 0
                case "sleep":   done = record.sleepHours >= 6.0
                case "steps":   done = record.steps >= 10_000
                default:        done = false
                }
                if done { insertLog(for: habit, on: record.date, context: context) }
            }

            for habit in manualHabits {
                let ord  = cal.ordinality(of: .day, in: .era, for: record.date) ?? 1
                var seed = UInt64(bitPattern: Int64(ord &* 2_654_435_761 &+ abs(habit.name.hashValue)))
                seed ^= seed >> 33; seed = seed &* 0xff51afd7ed558ccd; seed ^= seed >> 33
                let r    = Double(seed) / Double(UInt64.max)
                let prob = habitProb[habit.name] ?? 0.72
                if r < prob { insertLog(for: habit, on: record.date, context: context) }
            }
        }
    }

    private static func insertLog(for habit: Habit, on date: Date, context: ModelContext) {
        let noon = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date
        let log  = HabitLog(date: noon)
        habit.logs.append(log)
        context.insert(log)
    }
}
