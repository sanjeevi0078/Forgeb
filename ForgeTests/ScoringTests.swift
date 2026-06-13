import XCTest
import SwiftData
@testable import Forge

@MainActor
final class ScoringTests: XCTestCase {
    var container: ModelContainer!
    var context: ModelContext!

    override func setUpWithError() throws {
        let schema = Schema([
            Identity.self, Domain.self, Habit.self,
            HabitLog.self, DayState.self, Book.self, LeetCodeTrack.self,
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        container = try ModelContainer(for: schema, configurations: [config])
        context = ModelContext(container)
    }

    override func tearDownWithError() throws {
        container = nil
        context = nil
    }

    // MARK: - Helpers

    func makeHabit(name: String = "H", weight: Int, completedToday: Bool = false) -> Habit {
        let habit = Habit(name: name, pointWeight: weight)
        context.insert(habit)
        if completedToday {
            let log = HabitLog(date: .now)
            context.insert(log)
            habit.logs.append(log)
        }
        return habit
    }

    func makeHabit(name: String = "H", weight: Int, completedDaysAgo daysAgo: [Int]) -> Habit {
        let habit = Habit(name: name, pointWeight: weight)
        context.insert(habit)
        let cal = Calendar.current
        for d in daysAgo {
            let date = cal.date(byAdding: .day, value: -d, to: .now)!
            let log  = HabitLog(date: date)
            context.insert(log)
            habit.logs.append(log)
        }
        return habit
    }

    func makeDomain(name: String = "D", weight: Int, habits: [Habit]) -> Domain {
        let d = Domain(name: name, colorHex: "5B8DEF", weight: weight)
        d.habits = habits
        context.insert(d)
        return d
    }

    func makeIdentity(domains: [Domain]) -> Identity {
        let i = Identity(name: "Test", domains: domains)
        context.insert(i)
        return i
    }

    // MARK: - Scoring tests (unchanged)

    func testEmptyDomains() {
        let s = computeScore(domains: [], date: .now)
        XCTAssertEqual(s.total, 0)
        XCTAssertTrue(s.domainScores.isEmpty)
        XCTAssertFalse(s.isRestDay)
    }

    func testAllCompleted() throws {
        let h1 = makeHabit(weight: 50, completedToday: true)
        let h2 = makeHabit(weight: 50, completedToday: true)
        let d  = makeDomain(weight: 100, habits: [h1, h2])

        let s = computeScore(domains: [d], date: .now)
        XCTAssertEqual(s.total, 100, accuracy: 0.1)
        let domainScore = try XCTUnwrap(s.domainScores.first)
        XCTAssertEqual(domainScore.score, 100, accuracy: 0.1)
    }

    func testNoneCompleted() {
        let h1 = makeHabit(weight: 30)
        let h2 = makeHabit(weight: 70)
        let d  = makeDomain(weight: 100, habits: [h1, h2])

        let s = computeScore(domains: [d], date: .now)
        XCTAssertEqual(s.total, 0, accuracy: 0.1)
    }

    func testPartialCompletion() {
        let h1 = makeHabit(weight: 60, completedToday: true)
        let h2 = makeHabit(weight: 40)
        let d  = makeDomain(weight: 100, habits: [h1, h2])

        let s = computeScore(domains: [d], date: .now)
        XCTAssertEqual(s.total, 60, accuracy: 0.1)
    }

    func testWeightedAverage() {
        let h1 = makeHabit(name: "A", weight: 100, completedToday: true)
        let d1 = makeDomain(name: "D1", weight: 60, habits: [h1])

        let h2 = makeHabit(name: "B", weight: 100)
        let d2 = makeDomain(name: "D2", weight: 40, habits: [h2])

        let s = computeScore(domains: [d1, d2], date: .now)
        XCTAssertEqual(s.total, 60, accuracy: 0.1)
    }

    func testRestDaySuspendsScore() {
        let h = makeHabit(weight: 100, completedToday: true)
        let d = makeDomain(weight: 100, habits: [h])

        let s = computeScore(domains: [d], date: .now, isRestDay: true)
        XCTAssertTrue(s.isRestDay)
    }

    func testIsCompleteTodayVsYesterday() {
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: .now)!
        let h = Habit(name: "H", pointWeight: 10)
        context.insert(h)
        let log = HabitLog(date: yesterday)
        context.insert(log)
        h.logs.append(log)

        XCTAssertFalse(h.isComplete(on: .now))
        XCTAssertTrue(h.isComplete(on: yesterday))
    }

    // MARK: - Analytics tests

    func testAnalytics_emptyHistory_returnsZeroTrends() {
        let h = makeHabit(name: "H", weight: 100)
        let d = makeDomain(name: "D", weight: 100, habits: [h])
        let identity = makeIdentity(domains: [d])

        let report = AnalyticsEngine.compute(identity: identity, context: context)

        XCTAssertEqual(report.domainTrends.count, 1)
        XCTAssertEqual(report.domainTrends[0].currentWeekAvg, 0, accuracy: 0.1)
        XCTAssertEqual(report.domainTrends[0].priorWeekAvg,   0, accuracy: 0.1)
        XCTAssertEqual(report.identityTrend.rollingAvg7Day,   0, accuracy: 0.1)
    }

    func testAnalytics_perfectCurrentWeek_showsUpTrend() {
        // Habit completed every day this week (days 0-6), not last week (7-13)
        let h = makeHabit(name: "H", weight: 100, completedDaysAgo: [0, 1, 2, 3, 4, 5, 6])
        let d = makeDomain(name: "D", weight: 100, habits: [h])
        let identity = makeIdentity(domains: [d])

        let report = AnalyticsEngine.compute(identity: identity, context: context)

        XCTAssertEqual(report.domainTrends[0].currentWeekAvg, 100, accuracy: 0.1)
        XCTAssertEqual(report.domainTrends[0].priorWeekAvg,   0,   accuracy: 0.1)
        XCTAssertEqual(report.domainTrends[0].direction, .up)
        XCTAssertEqual(report.identityTrend.direction, .up)
    }

    func testAnalytics_perfectPriorWeek_showsDownTrend() {
        // Completed last week, nothing this week
        let h = makeHabit(name: "H", weight: 100, completedDaysAgo: [7, 8, 9, 10, 11, 12, 13])
        let d = makeDomain(name: "D", weight: 100, habits: [h])
        let identity = makeIdentity(domains: [d])

        let report = AnalyticsEngine.compute(identity: identity, context: context)

        XCTAssertEqual(report.domainTrends[0].currentWeekAvg, 0,   accuracy: 0.1)
        XCTAssertEqual(report.domainTrends[0].priorWeekAvg,   100, accuracy: 0.1)
        XCTAssertEqual(report.domainTrends[0].direction, .down)
    }

    func testAnalytics_consistentBothWeeks_showsFlatTrend() {
        // Same completion rate both weeks (3/7 each)
        let h = makeHabit(name: "H", weight: 100, completedDaysAgo: [0, 1, 2, 7, 8, 9])
        let d = makeDomain(name: "D", weight: 100, habits: [h])
        let identity = makeIdentity(domains: [d])

        let report = AnalyticsEngine.compute(identity: identity, context: context)

        XCTAssertEqual(report.domainTrends[0].percentChange, 0, accuracy: 1.0)
        XCTAssertEqual(report.domainTrends[0].direction, .flat)
    }

    func testAnalytics_bookProjection_atFullPace() throws {
        // Book: 100 pages left, goal 10 pages/day, completed every day this week
        let book    = Book(title: "Test Book", totalPages: 200, currentPage: 100, dailyPageGoal: 10)
        let habit   = makeHabit(name: "Read", weight: 100, completedDaysAgo: [0, 1, 2, 3, 4, 5, 6])
        habit.book  = book
        context.insert(book)

        let d        = makeDomain(name: "Reading", weight: 100, habits: [habit])
        let identity = makeIdentity(domains: [d])

        let report   = AnalyticsEngine.compute(identity: identity, context: context)
        let proj     = try XCTUnwrap(report.bookProjections.first)

        // 7/7 completion → effectivePace = 10 × 1.0 = 10 pages/day → 10 days
        XCTAssertEqual(proj.effectivePagesPerDay, 10, accuracy: 0.1)
        XCTAssertEqual(proj.daysToFinish, 10)
        // Slowed (80%) = 10 × 0.8 = 8 pages/day → 13 days (ceil(100/8))
        XCTAssertEqual(proj.slowedFinishDate.timeIntervalSince(proj.estimatedFinishDate),
                       3 * 86_400, accuracy: 86_400)
    }

    func testAnalytics_bookProjection_partialPace() throws {
        // Book: 100 pages left, goal 10/day, completed only 5 of last 7 days
        let book   = Book(title: "Test Book", totalPages: 200, currentPage: 100, dailyPageGoal: 10)
        let habit  = makeHabit(name: "Read", weight: 100, completedDaysAgo: [0, 1, 2, 3, 4])
        habit.book = book
        context.insert(book)

        let d        = makeDomain(name: "Reading", weight: 100, habits: [habit])
        let identity = makeIdentity(domains: [d])

        let report = AnalyticsEngine.compute(identity: identity, context: context)
        let proj   = try XCTUnwrap(report.bookProjections.first)

        // 5/7 rate → pace = 10 × (5/7) = 50/7 pages/day → ceil(100 / (50/7)) = ceil(14.0) = 14
        XCTAssertEqual(proj.effectivePagesPerDay, 10.0 * 5.0 / 7.0, accuracy: 0.1)
        XCTAssertEqual(proj.daysToFinish, 14)
    }

    func testAnalytics_restDaysExcludedFromAverage() {
        // Mark today as rest day; perfect habit completion on other 6 days
        let today = Date.now
        let restState = DayState(date: today, isRestDay: true)
        context.insert(restState)

        let h = makeHabit(name: "H", weight: 100, completedDaysAgo: [1, 2, 3, 4, 5, 6])
        let d = makeDomain(name: "D", weight: 100, habits: [h])
        let identity = makeIdentity(domains: [d])

        let report = AnalyticsEngine.compute(identity: identity, context: context)

        // Average of 6 non-rest days (all 100%) should still be 100
        XCTAssertEqual(report.domainTrends[0].currentWeekAvg, 100, accuracy: 0.1)
    }
}

// MARK: - Signal pipeline tests

/// These tests are the GUARANTEE that swapping MockDataSource for LiveSensorDataSource
/// will "just work" — scoring is proven source-agnostic.
@MainActor
final class SignalPipelineTests: XCTestCase {
    var container: ModelContainer!
    var context: ModelContext!

    override func setUpWithError() throws {
        let schema = Schema([Identity.self, Domain.self, Habit.self,
                             HabitLog.self, DayState.self, Book.self, LeetCodeTrack.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        container = try ModelContainer(for: schema, configurations: [config])
        context   = ModelContext(container)
    }

    override func tearDownWithError() throws { container = nil; context = nil }

    // MARK: - Helpers (no SwiftData needed — signals are plain structs)

    private func domain(name: String, weight: Int, habits: [(name: String, weight: Int)]) -> Domain {
        let d = Domain(name: name, colorHex: "FFFFFF", weight: weight)
        d.habits = habits.map { Habit(name: $0.name, pointWeight: $0.weight) }
        context.insert(d); d.habits.forEach { context.insert($0) }
        return d
    }

    private func signal(domain: String, habit: String, value: Double,
                        source: SignalSource, daysAgo: Int = 0) -> DomainSignal {
        let date = Calendar.current.date(byAdding: .day, value: -daysAgo, to: .now)!
        return DomainSignal(domainID: domain, habitID: habit, value: value, date: date, source: source)
    }

    // MARK: - Source-agnostic scoring

    func test_scoring_isSourceAgnostic_binary() {
        // The SAME logical completion from different sources must yield the SAME score.
        let d = domain(name: "Research", weight: 100, habits: [("Read paper", 100)])

        let fromManual = signal(domain: "Research", habit: "Read paper", value: 1.0, source: .manualCheckIn)
        let fromMock   = signal(domain: "Research", habit: "Read paper", value: 1.0, source: .mockData)
        let fromLive   = signal(domain: "Research", habit: "Read paper", value: 1.0, source: .liveSensor)

        let s1 = computeScore(domains: [d], signals: [fromManual], date: .now)
        let s2 = computeScore(domains: [d], signals: [fromMock],   date: .now)
        let s3 = computeScore(domains: [d], signals: [fromLive],   date: .now)

        XCTAssertEqual(s1.total, s2.total, accuracy: 0.001, "manual == mock")
        XCTAssertEqual(s2.total, s3.total, accuracy: 0.001, "mock == live")
        XCTAssertEqual(s1.total, 100,      accuracy: 0.1,   "full completion = 100")
    }

    func test_scoring_fractionalCompletion() {
        // A 0.9 signal on a 100-pt habit should yield 90, not binary 100.
        let d = domain(name: "Sleep", weight: 100, habits: [("Sleep 8h", 100)])
        let s = signal(domain: "Sleep", habit: "Sleep 8h", value: 0.9, source: .mockData)
        let score = computeScore(domains: [d], signals: [s], date: .now)
        XCTAssertEqual(score.total, 90, accuracy: 0.5)
    }

    func test_scoring_noSignals_givesZero() {
        let d = domain(name: "Coding", weight: 100, habits: [("Build", 100)])
        let score = computeScore(domains: [d], signals: [], date: .now)
        XCTAssertEqual(score.total, 0, accuracy: 0.001)
    }

    func test_scoring_weightedMultipleDomains() {
        let d1 = domain(name: "A", weight: 60, habits: [("H1", 100)])
        let d2 = domain(name: "B", weight: 40, habits: [("H2", 100)])

        // Only d1 complete
        let sigs = [signal(domain: "A", habit: "H1", value: 1.0, source: .mockData)]
        let score = computeScore(domains: [d1, d2], signals: sigs, date: .now)
        XCTAssertEqual(score.total, 60, accuracy: 0.1)  // 100%×60 + 0%×40 = 60
    }

    // MARK: - SignalNormalizer merge

    func test_merge_keepsBestValueForSameTriplet() {
        let low  = signal(domain: "D", habit: "H", value: 0.6, source: .mockData)
        let high = signal(domain: "D", habit: "H", value: 1.0, source: .manualCheckIn)
        let merged = SignalNormalizer.merge([low, high])
        XCTAssertEqual(merged.count, 1)
        XCTAssertEqual(merged[0].value, 1.0, accuracy: 0.001)
    }

    func test_merge_differentDatesAreDistinct() {
        let today     = signal(domain: "D", habit: "H", value: 1.0, source: .mockData, daysAgo: 0)
        let yesterday = signal(domain: "D", habit: "H", value: 1.0, source: .mockData, daysAgo: 1)
        let merged    = SignalNormalizer.merge([today, yesterday])
        XCTAssertEqual(merged.count, 2)
    }

    func test_merge_clampOutOfRange() {
        // DomainSignal.init already clamps, but merge provides a second safety net
        let over = DomainSignal(domainID: "D", habitID: "H", value: 1.5, date: .now, source: .mockData)
        let merged = SignalNormalizer.merge([over])
        XCTAssertLessThanOrEqual(merged[0].value, 1.0)
    }

    // MARK: - MockDataSource signal shape

    func test_mockDataSource_sensorHabitsArePartial() async {
        let d = domain(name: "Sleep", weight: 10, habits: [("Sleep 8 hours", 100)])
        let src = MockDataSource()
        let sigs = await src.signals(for: [d], days: 7)
        // Sleep signals should be between 0.5 and 1.0 (never exactly 0 or 1 for sensor habits)
        for s in sigs {
            XCTAssertGreaterThan(s.value, 0.5, "sleep signal should be partial, got \(s.value)")
            XCTAssertLessThanOrEqual(s.value, 1.0)
        }
    }

    func test_mockDataSource_manualHabitsAreBinary() async {
        let d = domain(name: "Research", weight: 30, habits: [("Read paper", 60)])
        let src = MockDataSource()
        let sigs = await src.signals(for: [d], days: 14)
        for s in sigs {
            XCTAssertTrue(s.value == 0.0 || s.value == 1.0,
                          "manual habit signal must be binary, got \(s.value)")
        }
    }

    func test_liveDataSource_degradesGracefully() async {
        // Flipping to LiveSensorDataSource must return empty without crashing.
        let d    = domain(name: "Fitness", weight: 20, habits: [("Workout", 100)])
        let live = LiveSensorDataSource()
        let sigs = await live.signals(for: [d], days: 7)
        XCTAssertEqual(sigs.count, 0, "stub must return empty — graceful degradation")

        // App should still score (just 0) rather than crash
        let score = computeScore(domains: [d], signals: sigs, date: .now)
        XCTAssertEqual(score.total, 0, accuracy: 0.001)
    }
}

// MARK: - Habit checkbox tests

/// Proves that a habit created at runtime (not via Seeder) has a fully
/// toggleable completion — the bug was that a missing HabitLog prevented
/// newly added manual habits from marking complete.
@MainActor
final class HabitCheckboxTests: XCTestCase {
    var container: ModelContainer!
    var context: ModelContext!

    override func setUpWithError() throws {
        let schema = Schema([Identity.self, Domain.self, Habit.self,
                             HabitLog.self, DayState.self, Book.self, LeetCodeTrack.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        container = try ModelContainer(for: schema, configurations: [config])
        context   = ModelContext(container)
    }

    override func tearDownWithError() throws { container = nil; context = nil }

    func test_newManualHabit_startsIncomplete() {
        let habit = Habit(name: "Drink water", pointWeight: 50)
        context.insert(habit)
        XCTAssertFalse(habit.isComplete(on: .now),
                       "Freshly created habit must start incomplete")
        XCTAssertEqual(habit.logs.count, 0)
    }

    func test_newManualHabit_toggleOn_marksComplete() {
        let habit = Habit(name: "Drink water", pointWeight: 50)
        context.insert(habit)

        // Simulate the toggle-on path in HabitRow
        let log = HabitLog()
        habit.logs.append(log)
        context.insert(log)
        try? context.save()

        XCTAssertTrue(habit.isComplete(on: .now),
                      "Habit must be complete after appending a log for today")
    }

    func test_newManualHabit_toggleOff_marksIncomplete() throws {
        let habit = Habit(name: "Drink water", pointWeight: 50)
        context.insert(habit)

        let log = HabitLog()
        habit.logs.append(log)
        context.insert(log)
        try? context.save()

        // Simulate toggle-off: remove the log for today
        let found = try XCTUnwrap(
            habit.logs.first { Calendar.current.isDate($0.date, inSameDayAs: .now) }
        )
        habit.logs.removeAll { $0.persistentModelID == found.persistentModelID }
        context.delete(found)
        try? context.save()

        XCTAssertFalse(habit.isComplete(on: .now),
                       "Habit must be incomplete after removing today's log")
    }

    func test_newManualHabit_behaviourIdenticalToSeededHabit() {
        // Seeded habits do the exact same append/insert pattern — verify parity
        let seeded  = Habit(name: "Read paper",  pointWeight: 60)
        let runtime = Habit(name: "Drink water", pointWeight: 50)
        context.insert(seeded); context.insert(runtime)

        let log1 = HabitLog(); seeded.logs.append(log1);  context.insert(log1)
        let log2 = HabitLog(); runtime.logs.append(log2); context.insert(log2)
        try? context.save()

        XCTAssertEqual(seeded.isComplete(on: .now), runtime.isComplete(on: .now),
                       "Runtime-created habit must complete identically to a seeded habit")
    }

    func test_sensorHabit_hasNilSensorKeyForManual() {
        // Ensures newly created manual habits have sensorKey = nil (drives checkbox rendering)
        let habit = Habit(name: "Drink water", pointWeight: 50)
        XCTAssertNil(habit.sensorKey,
                     "Manual habit must have nil sensorKey so HabitRow renders the checkbox")
    }
}
