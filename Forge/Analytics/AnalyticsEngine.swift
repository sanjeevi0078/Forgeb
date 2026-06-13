import Foundation
import SwiftData

// MARK: - Output types

struct DomainTrend: Identifiable {
    enum Direction { case up, down, flat }
    let id: String          // domain name
    let domainName: String
    let colorHex: String
    let currentWeekAvg: Double      // 0–100
    let priorWeekAvg: Double        // 0–100
    let percentChange: Double       // signed; +10 = 10% improvement vs prior week
    let direction: Direction
}

struct IdentityTrend {
    enum Direction { case up, down, flat }
    let rollingAvg7Day: Double
    let priorAvg7Day: Double
    let weekOverWeekChange: Double  // signed %
    let direction: Direction
}

struct BookProjection: Identifiable {
    let id: String              // habit name
    let habitName: String
    let bookTitle: String
    let currentPage: Int
    let totalPages: Int
    let effectivePagesPerDay: Double    // dailyGoal × recent completion rate
    let daysToFinish: Int               // at current pace
    let estimatedFinishDate: Date
    let slowedFinishDate: Date          // at 80% of current pace
}

struct AnalyticsReport {
    let domainTrends: [DomainTrend]
    let identityTrend: IdentityTrend
    let bookProjections: [BookProjection]
    let generatedAt: Date

    var isEmpty: Bool { domainTrends.isEmpty }

    static let empty = AnalyticsReport(
        domainTrends: [],
        identityTrend: IdentityTrend(
            rollingAvg7Day: 0, priorAvg7Day: 0,
            weekOverWeekChange: 0, direction: .flat
        ),
        bookProjections: [],
        generatedAt: .now
    )
}

// MARK: - Engine

/// Pure deterministic analytics — no AI, no randomness.
/// All numbers here are facts computed from SwiftData; the AI coach only phrases them.
enum AnalyticsEngine {

    @MainActor
    static func compute(identity: Identity, context: ModelContext) -> AnalyticsReport {
        let cal   = Calendar.current
        let today = Date.now

        // Build 14-day score history (index 0 = today, 13 = two weeks ago)
        let history: [(date: Date, score: DailyScore)] = (0..<14).compactMap { offset in
            guard let date = cal.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let isRest = DayState.find(for: date, in: context)?.isRestDay ?? false
            return (date, computeScore(domains: identity.domains, date: date, isRestDay: isRest))
        }

        // Exclude rest days from averages so they don't drag scores down
        let current = history.prefix(7).filter  { !$0.score.isRestDay }
        let prior   = history.dropFirst(7).filter { !$0.score.isRestDay }

        // Domain trends
        let domainTrends: [DomainTrend] = identity.domains.map { domain in
            let cAvg = current.compactMap { $0.score.domainScores.first { $0.name == domain.name }?.score }.average
            let pAvg = prior.compactMap   { $0.score.domainScores.first { $0.name == domain.name }?.score }.average
            let change = pAvg > 1 ? (cAvg - pAvg) / pAvg * 100
                       : (cAvg > 0 ? 100.0 : 0.0)
            return DomainTrend(
                id: domain.name,
                domainName: domain.name,
                colorHex: domain.colorHex,
                currentWeekAvg: cAvg,
                priorWeekAvg: pAvg,
                percentChange: change,
                direction: change > 5 ? .up : change < -5 ? .down : .flat
            )
        }

        // Identity trend
        let cTotal = current.map { $0.score.total }.average
        let pTotal = prior.map   { $0.score.total }.average
        let idChange = pTotal > 1 ? (cTotal - pTotal) / pTotal * 100
                     : (cTotal > 0 ? 100.0 : 0.0)
        let identityTrend = IdentityTrend(
            rollingAvg7Day: cTotal,
            priorAvg7Day:   pTotal,
            weekOverWeekChange: idChange,
            direction: idChange > 5 ? .up : idChange < -5 ? .down : .flat
        )

        // Book projections
        let bookProjections: [BookProjection] = identity.domains.flatMap { domain in
            domain.habits.compactMap { habit -> BookProjection? in
                guard let book = habit.book,
                      book.totalPages > 0,
                      book.currentPage < book.totalPages else { return nil }

                // Effective pace: dailyPageGoal × fraction of last 7 days completed
                let completedDays = (0..<7).filter { offset -> Bool in
                    guard let d = cal.date(byAdding: .day, value: -offset, to: today) else { return false }
                    return habit.isComplete(on: d)
                }.count

                let rate          = Double(completedDays) / 7.0
                let effectivePace = Double(book.dailyPageGoal) * max(rate, 0.01)  // floor avoids ÷0
                let remaining     = book.totalPages - book.currentPage

                let daysNormal = Int(ceil(Double(remaining) / effectivePace))
                let daysSlow   = Int(ceil(Double(remaining) / (effectivePace * 0.8)))

                return BookProjection(
                    id: habit.name,
                    habitName: habit.name,
                    bookTitle: book.title,
                    currentPage: book.currentPage,
                    totalPages: book.totalPages,
                    effectivePagesPerDay: effectivePace,
                    daysToFinish: daysNormal,
                    estimatedFinishDate: cal.date(byAdding: .day, value: daysNormal, to: today) ?? today,
                    slowedFinishDate:    cal.date(byAdding: .day, value: daysSlow,   to: today) ?? today
                )
            }
        }

        return AnalyticsReport(
            domainTrends:    domainTrends,
            identityTrend:   identityTrend,
            bookProjections: bookProjections,
            generatedAt:     today
        )
    }

    // MARK: - Score history (for charts)

    @MainActor
    static func scoreHistory(
        identity: Identity,
        context: ModelContext,
        days: Int = 30
    ) -> [(date: Date, score: Double, isRestDay: Bool)] {
        let cal   = Calendar.current
        let today = Date.now
        return (0..<days).compactMap { offset in
            guard let date = cal.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let isRest = DayState.find(for: date, in: context)?.isRestDay ?? false
            let s      = computeScore(domains: identity.domains, date: date, isRestDay: isRest)
            return (date, s.total, isRest)
        }
    }
}

// MARK: - Array helpers

private extension Array where Element == Double {
    var average: Double { isEmpty ? 0 : reduce(0, +) / Double(count) }
}

