import Foundation
import SwiftData

public enum XPAction: Sendable, Equatable {
    case listenFullCard
    case recordToisanPronunciation
    case masterWord
    case completeQuiz(correctCount: Int, totalCount: Int)

    public var xpAmount: Int {
        switch self {
        case .listenFullCard:
            return 5
        case .recordToisanPronunciation:
            return 25
        case .masterWord:
            return 15
        case .completeQuiz(let correctCount, let totalCount):
            let clampedCorrect = max(0, min(correctCount, totalCount))
            let accuracyBonus = clampedCorrect * 4
            return 30 + accuracyBonus
        }
    }

    public var label: String {
        switch self {
        case .listenFullCard:
            return "Listened to Card"
        case .recordToisanPronunciation:
            return "Toisan Voice Recorded"
        case .masterWord:
            return "Word Mastered!"
        case .completeQuiz(let correct, let total):
            return "Quiz Complete (\(correct)/\(total))"
        }
    }

    public var storageKey: String {
        switch self {
        case .listenFullCard: return "listen-full-card"
        case .recordToisanPronunciation: return "record-toisan-pronunciation"
        case .masterWord: return "master-word"
        case .completeQuiz: return "complete-quiz"
        }
    }
}

public enum QuizLanguage: String, CaseIterable, Sendable {
    case english = "English"
    case mandarin = "Mandarin"
    case spanish = "Spanish"
    case toisan = "Toisan"

    public var languageCode: String {
        switch self {
        case .english: return "en-US"
        case .mandarin: return "zh-CN"
        case .spanish: return "es-MX"
        case .toisan: return "zh-HK"
        }
    }
}

public struct QuizQuestion: Identifiable {
    public let id: String
    public let targetCard: Flashcard
    public let language: QuizLanguage
    public let choices: [Flashcard]

    public init(targetCard: Flashcard, language: QuizLanguage, choices: [Flashcard]) {
        self.id = "\(targetCard.id)-\(language.rawValue)"
        self.targetCard = targetCard
        self.language = language
        self.choices = choices
    }
}

public struct MilestoneBadge: Identifiable, Sendable, Equatable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let systemImage: String
    public let colorHex: String
    public let isUnlocked: Bool

    public init(
        id: String,
        title: String,
        subtitle: String,
        systemImage: String,
        colorHex: String,
        isUnlocked: Bool
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.colorHex = colorHex
        self.isUnlocked = isUnlocked
    }
}

@MainActor
public final class GamificationEngine {
    public let context: ModelContext

    public init(context: ModelContext) {
        self.context = context
    }

    @discardableResult
    public func awardXP(
        _ action: XPAction,
        to member: FamilyMember,
        now: Date = Date()
    ) throws -> Int {
        normalizePeriods(for: member, now: now)
        updateStreak(for: member, now: now)

        let points = action.xpAmount
        member.xpPoints += points
        member.dailyXPEarned += points
        member.weeklyXPEarned += points
        member.lastActiveDate = now

        context.insert(XPEvent(
            memberId: member.id,
            points: points,
            actionRaw: action.storageKey,
            occurredAt: now,
            member: member
        ))

        switch action {
        case .recordToisanPronunciation:
            member.toisanRecordingsCount += 1
        case .completeQuiz:
            member.quizzesCompleted += 1
        case .listenFullCard, .masterWord:
            break
        }

        try context.save()
        return points
    }

    public func currentDailyXP(for member: FamilyMember, now: Date = Date()) -> Int {
        Calendar.current.isDate(member.dailyXPDate, inSameDayAs: now) ? member.dailyXPEarned : 0
    }

    public func currentWeeklyXP(for member: FamilyMember, now: Date = Date()) -> Int {
        Calendar.current.isDate(member.weeklyXPStartDate, equalTo: now, toGranularity: .weekOfYear)
            ? member.weeklyXPEarned
            : 0
    }

    public func dailyGoalProgress(for member: FamilyMember, now: Date = Date()) -> Double {
        let goal = max(1, member.dailyXPGoal)
        let earned = currentDailyXP(for: member, now: now)
        return min(1.0, Double(earned) / Double(goal))
    }

    public func badges(for member: FamilyMember, masteredCount: Int, now: Date = Date()) -> [MilestoneBadge] {
        let dailyXP = currentDailyXP(for: member, now: now)
        return [
            MilestoneBadge(
                id: "first-10-words",
                title: "First 10 Words",
                subtitle: "Master 10 flashcards",
                systemImage: "10.circle.fill",
                colorHex: "#3B82F6",
                isUnlocked: masteredCount >= 10
            ),
            MilestoneBadge(
                id: "50-words",
                title: "Polyglot Explorer",
                subtitle: "Master 50 flashcards",
                systemImage: "globe.americas.fill",
                colorHex: "#10B981",
                isUnlocked: masteredCount >= 50
            ),
            MilestoneBadge(
                id: "7-day-streak",
                title: "7-Day Streak",
                subtitle: "Learn 7 days in a row",
                systemImage: "flame.fill",
                colorHex: "#EF4444",
                isUnlocked: member.currentStreak >= 7
            ),
            MilestoneBadge(
                id: "toisan-contributor",
                title: "Toisan Voice Contributor",
                subtitle: "Record a custom Toisan word",
                systemImage: "mic.fill",
                colorHex: "#8B5CF6",
                isUnlocked: member.toisanRecordingsCount >= 1
            ),
            MilestoneBadge(
                id: "quiz-champion",
                title: "Quiz Champion",
                subtitle: "Complete 3 Audio Quizzes",
                systemImage: "trophy.fill",
                colorHex: "#F59E0B",
                isUnlocked: member.quizzesCompleted >= 3
            ),
            MilestoneBadge(
                id: "daily-goal",
                title: "Daily Goal Crusher",
                subtitle: "Hit your daily XP target",
                systemImage: "bolt.circle.fill",
                colorHex: "#EC4899",
                isUnlocked: dailyXP >= member.dailyXPGoal
            ),
        ]
    }

    public static func generateQuiz(
        from cards: [Flashcard],
        count: Int = 5,
        includeToisan: Bool = true
    ) -> [QuizQuestion] {
        guard cards.count >= 4 else { return [] }
        let shuffled = cards.shuffled()
        let targets = Array(shuffled.prefix(min(count, cards.count)))
        let languages: [QuizLanguage] = includeToisan ? [.mandarin, .spanish, .toisan] : [.mandarin, .spanish]

        return targets.enumerated().map { index, target in
            let distractors = cards
                .filter { $0.id != target.id }
                .shuffled()
                .prefix(3)
            let choices = ([target] + distractors).shuffled()
            let language = languages[index % languages.count]
            return QuizQuestion(targetCard: target, language: language, choices: choices)
        }
    }

    /// Stable leaderboard ordering: primary metric first, then mastered words,
    /// then streak, then all-time XP for a deterministic final order.
    public static func rankMembers(
        _ members: [FamilyMember],
        primaryScore: (FamilyMember) -> Int,
        wordsMastered: (FamilyMember) -> Int
    ) -> [FamilyMember] {
        members.sorted { lhs, rhs in
            let leftPrimary = primaryScore(lhs)
            let rightPrimary = primaryScore(rhs)
            if leftPrimary != rightPrimary { return leftPrimary > rightPrimary }

            let leftMastered = wordsMastered(lhs)
            let rightMastered = wordsMastered(rhs)
            if leftMastered != rightMastered { return leftMastered > rightMastered }
            if lhs.currentStreak != rhs.currentStreak { return lhs.currentStreak > rhs.currentStreak }
            if lhs.xpPoints != rhs.xpPoints { return lhs.xpPoints > rhs.xpPoints }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    // MARK: - Helpers

    private func normalizePeriods(for member: FamilyMember, now: Date) {
        let calendar = Calendar.current
        if !calendar.isDate(member.dailyXPDate, inSameDayAs: now) {
            member.dailyXPEarned = 0
            member.dailyXPDate = now
        }
        if !calendar.isDate(member.weeklyXPStartDate, equalTo: now, toGranularity: .weekOfYear) {
            member.weeklyXPEarned = 0
            member.weeklyXPStartDate = now
        }
    }

    private func updateStreak(for member: FamilyMember, now: Date) {
        let calendar = Calendar.current
        if calendar.isDateInYesterday(member.lastActiveDate) {
            member.currentStreak += 1
        } else if !calendar.isDateInToday(member.lastActiveDate) {
            member.currentStreak = 1
        } else if member.currentStreak == 0 {
            member.currentStreak = 1
        }
    }
}
