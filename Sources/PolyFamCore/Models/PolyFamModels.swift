import Foundation
import SwiftData

public enum FamilyRole: String, Codable, CaseIterable, Sendable {
    case adult
    case child

    public var displayName: String {
        switch self {
        case .adult: return "Parent / Adult"
        case .child: return "Child"
        }
    }
}

@Model
public final class FamilyMember {
    public var id: UUID = UUID()
    public var name: String = ""
    public var avatarEmoji: String = "🐻"
    public var avatarBackgroundHex: String = "#4F46E5"
    public var roleRaw: String = FamilyRole.adult.rawValue
    public var xpPoints: Int = 0
    public var currentStreak: Int = 0
    public var lastActiveDate: Date = Date()
    public var appleUserID: String?

    // Gamification & Goal tracking
    public var dailyXPGoal: Int = 50
    public var dailyXPEarned: Int = 0
    public var dailyXPDate: Date = Date()
    public var weeklyXPEarned: Int = 0
    public var weeklyXPStartDate: Date = Date()
    public var quizzesCompleted: Int = 0
    public var toisanRecordingsCount: Int = 0
    @Relationship(inverse: \XPEvent.member)
    public var xpEvents: [XPEvent]? = []

    // Profile display & audio preferences
    public var showToisan: Bool = true
    public var showPhonetics: Bool = true
    public var autoPlayAudio: Bool = false

    public var totalXP: Int { xpPoints }

    @Relationship(deleteRule: .cascade, inverse: \WordProgress.member)
    public var progressEntries: [WordProgress]? = []

    public var role: FamilyRole {
        get { FamilyRole(rawValue: roleRaw) ?? .adult }
        set { roleRaw = newValue.rawValue }
    }

    public init(
        id: UUID = UUID(),
        name: String,
        avatarEmoji: String = "🐻",
        avatarBackgroundHex: String = "#4F46E5",
        role: FamilyRole = .adult,
        xpPoints: Int = 0,
        currentStreak: Int = 0,
        lastActiveDate: Date = Date(),
        appleUserID: String? = nil,
        dailyXPGoal: Int = 50,
        dailyXPEarned: Int = 0,
        dailyXPDate: Date = Date(),
        weeklyXPEarned: Int = 0,
        weeklyXPStartDate: Date = Date(),
        quizzesCompleted: Int = 0,
        toisanRecordingsCount: Int = 0,
        showToisan: Bool = true,
        showPhonetics: Bool = true,
        autoPlayAudio: Bool = false
    ) {
        self.id = id
        self.name = name
        self.avatarEmoji = avatarEmoji
        self.avatarBackgroundHex = avatarBackgroundHex
        self.roleRaw = role.rawValue
        self.xpPoints = xpPoints
        self.currentStreak = currentStreak
        self.lastActiveDate = lastActiveDate
        self.appleUserID = appleUserID
        self.dailyXPGoal = dailyXPGoal
        self.dailyXPEarned = dailyXPEarned
        self.dailyXPDate = dailyXPDate
        self.weeklyXPEarned = weeklyXPEarned
        self.weeklyXPStartDate = weeklyXPStartDate
        self.quizzesCompleted = quizzesCompleted
        self.toisanRecordingsCount = toisanRecordingsCount
        self.showToisan = showToisan
        self.showPhonetics = showPhonetics
        self.autoPlayAudio = autoPlayAudio
    }
}

@Model
public final class XPEvent {
    public var id: UUID = UUID()
    public var memberId: UUID = UUID()
    public var points: Int = 0
    public var actionRaw: String = ""
    public var occurredAt: Date = Date()
    public var member: FamilyMember?

    public init(
        id: UUID = UUID(),
        memberId: UUID,
        points: Int,
        actionRaw: String,
        occurredAt: Date = Date(),
        member: FamilyMember? = nil
    ) {
        self.id = id
        self.memberId = memberId
        self.points = points
        self.actionRaw = actionRaw
        self.occurredAt = occurredAt
        self.member = member
    }
}

@Model
public final class Topic {
    public var id: String = ""
    public var title: String = ""
    public var iconName: String = "book.fill"
    public var themeColorHex: String = "#4F46E5"
    public var packVersion: Int = 1
    public var remotePackURL: String = ""
    public var isDownloadedOffline: Bool = false
    public var sortOrder: Int = 0

    @Relationship(deleteRule: .cascade, inverse: \Flashcard.topic)
    public var flashcards: [Flashcard]? = []

    public init(
        id: String,
        title: String,
        iconName: String = "book.fill",
        themeColorHex: String = "#4F46E5",
        packVersion: Int = 1,
        remotePackURL: String = "",
        isDownloadedOffline: Bool = false,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.title = title
        self.iconName = iconName
        self.themeColorHex = themeColorHex
        self.packVersion = packVersion
        self.remotePackURL = remotePackURL
        self.isDownloadedOffline = isDownloadedOffline
        self.sortOrder = sortOrder
    }
}

@Model
public final class Flashcard {
    public var id: String = ""
    public var topicId: String = ""
    public var imageAssetName: String = "photo"
    public var emoji: String = "🌟"
    public var themeColorHex: String = "#4F46E5"

    public var englishText: String = ""
    public var englishPhonetic: String = ""

    public var spanishText: String = ""
    public var spanishPhonetic: String = ""

    public var mandarinCharacters: String = ""
    public var mandarinPinyin: String = ""

    public var toisanCharacters: String?
    public var toisanPhonetic: String?
    public var toisanAudioFilename: String?

    public var topic: Topic?

    @Relationship(deleteRule: .cascade, inverse: \WordProgress.card)
    public var progressEntries: [WordProgress]? = []

    public init(
        id: String,
        topicId: String,
        imageAssetName: String,
        emoji: String = "🌟",
        themeColorHex: String = "#4F46E5",
        englishText: String,
        englishPhonetic: String,
        spanishText: String,
        spanishPhonetic: String,
        mandarinCharacters: String,
        mandarinPinyin: String,
        toisanCharacters: String? = nil,
        toisanPhonetic: String? = nil,
        toisanAudioFilename: String? = nil,
        topic: Topic? = nil
    ) {
        self.id = id
        self.topicId = topicId
        self.imageAssetName = imageAssetName
        self.emoji = emoji
        self.themeColorHex = themeColorHex
        self.englishText = englishText
        self.englishPhonetic = englishPhonetic
        self.spanishText = spanishText
        self.spanishPhonetic = spanishPhonetic
        self.mandarinCharacters = mandarinCharacters
        self.mandarinPinyin = mandarinPinyin
        self.toisanCharacters = toisanCharacters
        self.toisanPhonetic = toisanPhonetic
        self.toisanAudioFilename = toisanAudioFilename
        self.topic = topic
    }
}

@Model
public final class WordProgress {
    public var id: UUID = UUID()
    public var memberId: UUID = UUID()
    public var cardId: String = ""
    public var timesPracticed: Int = 0
    public var isMastered: Bool = false
    public var isBookmarked: Bool = false
    public var lastReviewedDate: Date = Date()

    public var member: FamilyMember?
    public var card: Flashcard?

    public init(
        id: UUID = UUID(),
        memberId: UUID,
        cardId: String,
        timesPracticed: Int = 0,
        isMastered: Bool = false,
        lastReviewedDate: Date = Date(),
        member: FamilyMember? = nil,
        card: Flashcard? = nil
    ) {
        self.id = id
        self.memberId = memberId
        self.cardId = cardId
        self.timesPracticed = timesPracticed
        self.isMastered = isMastered
        self.lastReviewedDate = lastReviewedDate
        self.member = member
        self.card = card
    }
}

public enum PolyFamSchema {
    public static func makeModelContainer(inMemory: Bool = false, cloudKitEnabled: Bool = false) throws -> ModelContainer {
        let schema = Schema([
            FamilyMember.self,
            Topic.self,
            Flashcard.self,
            WordProgress.self,
            XPEvent.self,
        ])
        let configuration: ModelConfiguration
        if inMemory {
            configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        } else if cloudKitEnabled {
            configuration = ModelConfiguration(schema: schema, cloudKitDatabase: .private("automatic"))
        } else {
            configuration = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
        }
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
