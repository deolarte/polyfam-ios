import Foundation
import SwiftData

@MainActor
public final class PolyFamRepository {
    public let context: ModelContext

    public init(context: ModelContext) {
        self.context = context
    }

    // MARK: - Seeding

    public func seedIfNeeded() throws {
        let existingTopics = try fetchTopics()
        if existingTopics.isEmpty {
            var topicById: [String: Topic] = [:]
            for item in SeedData.topics {
                let topic = Topic(
                    id: item.id,
                    title: item.title,
                    iconName: item.iconName,
                    packVersion: 1,
                    remotePackURL: "",
                    isDownloadedOffline: true,
                    sortOrder: item.sortOrder
                )
                context.insert(topic)
                topicById[item.id] = topic
            }

            for card in SeedData.cards {
                let model = Flashcard(
                    id: card.id,
                    topicId: card.topicId,
                    imageAssetName: card.imageAssetName,
                    englishText: card.englishText,
                    englishPhonetic: card.englishPhonetic,
                    spanishText: card.spanishText,
                    spanishPhonetic: card.spanishPhonetic,
                    mandarinCharacters: card.mandarinCharacters,
                    mandarinPinyin: card.mandarinPinyin,
                    toisanCharacters: card.toisanCharacters,
                    toisanPhonetic: card.toisanPhonetic,
                    topic: topicById[card.topicId]
                )
                context.insert(model)
            }
        }

        let existingMembers = try fetchFamilyMembers()
        if existingMembers.isEmpty {
            for member in SeedData.defaultMembers {
                context.insert(FamilyMember(
                    name: member.name,
                    avatarEmoji: member.emoji,
                    role: member.role
                ))
            }
        }

        try context.save()
    }

    // MARK: - Family Members

    public func fetchFamilyMembers() throws -> [FamilyMember] {
        let descriptor = FetchDescriptor<FamilyMember>(
            sortBy: [SortDescriptor(\.xpPoints, order: .reverse), SortDescriptor(\.name)]
        )
        return try context.fetch(descriptor)
    }

    public func addFamilyMember(name: String, avatarEmoji: String, role: FamilyRole) throws -> FamilyMember {
        let member = FamilyMember(name: name, avatarEmoji: avatarEmoji, role: role)
        context.insert(member)
        try context.save()
        return member
    }

    public func linkAppleUser(member: FamilyMember, appleUserID: String) throws {
        member.appleUserID = appleUserID
        try context.save()
    }

    // MARK: - Topics & Flashcards

    public func fetchTopics(downloadedOnly: Bool = false) throws -> [Topic] {
        let descriptor = FetchDescriptor<Topic>(
            sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.title)]
        )
        let all = try context.fetch(descriptor)
        return downloadedOnly ? all.filter(\.isDownloadedOffline) : all
    }

    public func fetchFlashcards(topicId: String? = nil) throws -> [Flashcard] {
        let descriptor = FetchDescriptor<Flashcard>(
            sortBy: [SortDescriptor(\.topicId), SortDescriptor(\.englishText)]
        )
        let all = try context.fetch(descriptor)
        guard let topicId, !topicId.isEmpty else { return all }
        return all.filter { $0.topicId == topicId }
    }

    public func shuffledFlashcards(topicId: String? = nil) throws -> [Flashcard] {
        try fetchFlashcards(topicId: topicId).shuffled()
    }

    public func upsertRemotePack(
        topicId: String,
        title: String,
        iconName: String,
        version: Int,
        remotePackURL: String,
        cards: [PackCardPayload]
    ) throws {
        let existingTopics = try fetchTopics()
        let topic: Topic
        if let found = existingTopics.first(where: { $0.id == topicId }) {
            topic = found
            topic.title = title
            topic.iconName = iconName
            topic.packVersion = version
            topic.remotePackURL = remotePackURL
            topic.isDownloadedOffline = true
        } else {
            topic = Topic(
                id: topicId,
                title: title,
                iconName: iconName,
                packVersion: version,
                remotePackURL: remotePackURL,
                isDownloadedOffline: true,
                sortOrder: existingTopics.count + 1
            )
            context.insert(topic)
        }

        let existingCards = try fetchFlashcards(topicId: topicId)
        let existingById = Dictionary(uniqueKeysWithValues: existingCards.map { ($0.id, $0) })

        for payload in cards {
            if let card = existingById[payload.id] {
                card.imageAssetName = payload.imageAssetName
                card.englishText = payload.englishText
                card.englishPhonetic = payload.englishPhonetic
                card.spanishText = payload.spanishText
                card.spanishPhonetic = payload.spanishPhonetic
                card.mandarinCharacters = payload.mandarinCharacters
                card.mandarinPinyin = payload.mandarinPinyin
                card.toisanCharacters = payload.toisanCharacters
                card.toisanPhonetic = payload.toisanPhonetic
                card.toisanAudioFilename = payload.toisanAudioFilename ?? card.toisanAudioFilename
                card.topic = topic
            } else {
                let card = Flashcard(
                    id: payload.id,
                    topicId: topicId,
                    imageAssetName: payload.imageAssetName,
                    englishText: payload.englishText,
                    englishPhonetic: payload.englishPhonetic,
                    spanishText: payload.spanishText,
                    spanishPhonetic: payload.spanishPhonetic,
                    mandarinCharacters: payload.mandarinCharacters,
                    mandarinPinyin: payload.mandarinPinyin,
                    toisanCharacters: payload.toisanCharacters,
                    toisanPhonetic: payload.toisanPhonetic,
                    toisanAudioFilename: payload.toisanAudioFilename,
                    topic: topic
                )
                context.insert(card)
            }
        }
        try context.save()
    }

    public func markTopicRemovedOffline(topicId: String) throws {
        if let topic = try fetchTopics().first(where: { $0.id == topicId }) {
            topic.isDownloadedOffline = false
            try context.save()
        }
    }

    public func updateToisanRecording(card: Flashcard, filename: String) throws {
        card.toisanAudioFilename = filename
        try context.save()
    }

    // MARK: - Progress & Gamification

    public func recordPractice(
        member: FamilyMember,
        card: Flashcard,
        markMastered: Bool = false,
        now: Date = Date()
    ) throws {
        let memberId = member.id
        let cardId = card.id
        let allProgress = try context.fetch(FetchDescriptor<WordProgress>())
        let progress: WordProgress
        if let existing = allProgress.first(where: { $0.memberId == memberId && $0.cardId == cardId }) {
            progress = existing
        } else {
            progress = WordProgress(memberId: memberId, cardId: cardId, member: member, card: card)
            context.insert(progress)
        }

        progress.timesPracticed += 1
        if markMastered || progress.timesPracticed >= 3 {
            progress.isMastered = true
        }
        progress.lastReviewedDate = now

        // Update member XP and daily streak
        let calendar = Calendar.current
        if calendar.isDateInYesterday(member.lastActiveDate) {
            member.currentStreak += 1
        } else if !calendar.isDateInToday(member.lastActiveDate) {
            member.currentStreak = max(1, member.currentStreak == 0 ? 1 : 1)
        } else if member.currentStreak == 0 {
            member.currentStreak = 1
        }

        member.lastActiveDate = now
        member.xpPoints += markMastered ? 15 : 10

        try context.save()
    }

    public func masteredCount(for member: FamilyMember) throws -> Int {
        let memberId = member.id
        let allProgress = try context.fetch(FetchDescriptor<WordProgress>())
        return allProgress.filter { $0.memberId == memberId && $0.isMastered }.count
    }
}
