import Foundation
import SwiftData

@MainActor
public final class PolyFamRepository {
    public let context: ModelContext
    public let gamification: GamificationEngine

    public init(context: ModelContext) {
        self.context = context
        self.gamification = GamificationEngine(context: context)
    }

    // MARK: - Seeding

    public func seedIfNeeded() throws {
        let existingTopics = try fetchTopics()
        var topicById = Dictionary(uniqueKeysWithValues: existingTopics.map { ($0.id, $0) })

        for item in SeedData.topics {
            if let existing = topicById[item.id] {
                existing.title = item.title
                existing.iconName = item.iconName
                existing.themeColorHex = item.themeColorHex
                existing.sortOrder = item.sortOrder
            } else {
                let topic = Topic(
                    id: item.id,
                    title: item.title,
                    iconName: item.iconName,
                    themeColorHex: item.themeColorHex,
                    packVersion: 2,
                    remotePackURL: "",
                    isDownloadedOffline: true,
                    sortOrder: item.sortOrder
                )
                context.insert(topic)
                topicById[item.id] = topic
            }
        }

        let existingCards = try fetchFlashcards()
        let existingCardsById = Dictionary(uniqueKeysWithValues: existingCards.map { ($0.id, $0) })

        for card in SeedData.cards {
            if let existing = existingCardsById[card.id] {
                existing.emoji = card.emoji
                existing.themeColorHex = card.themeColorHex
                existing.topic = topicById[card.topicId]
            } else {
                let model = Flashcard(
                    id: card.id,
                    topicId: card.topicId,
                    imageAssetName: card.imageAssetName,
                    emoji: card.emoji,
                    themeColorHex: card.themeColorHex,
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
                    avatarBackgroundHex: member.backgroundHex,
                    role: member.role
                ))
            }
        }

        try context.save()
        try reconcileLegacyXPIfNeeded(for: existingMembers)
    }

    // MARK: - Family Members

    public func fetchFamilyMembers() throws -> [FamilyMember] {
        let descriptor = FetchDescriptor<FamilyMember>(
            sortBy: [SortDescriptor(\.xpPoints, order: .reverse), SortDescriptor(\.name)]
        )
        return try context.fetch(descriptor)
    }

    public func fetchXPEvents(for member: FamilyMember) throws -> [XPEvent] {
        let memberID = member.id
        let descriptor = FetchDescriptor<XPEvent>(
            predicate: #Predicate { $0.memberId == memberID },
            sortBy: [SortDescriptor(\.occurredAt)]
        )
        return try context.fetch(descriptor)
    }

    private func reconcileLegacyXPIfNeeded(for members: [FamilyMember]) throws {
        for member in members where member.xpPoints > 0 {
            let events = try fetchXPEvents(for: member)
            guard events.isEmpty else { continue }
            let now = Date()
            member.dailyXPEarned = member.xpPoints
            member.dailyXPDate = now
            member.weeklyXPEarned = member.xpPoints
            member.weeklyXPStartDate = now
            context.insert(XPEvent(
                memberId: member.id,
                points: member.xpPoints,
                actionRaw: "legacy-total",
                occurredAt: member.lastActiveDate,
                member: member
            ))
        }
        try context.save()
    }

    public func addFamilyMember(
        name: String,
        avatarEmoji: String,
        avatarBackgroundHex: String = "#4F46E5",
        role: FamilyRole,
        dailyXPGoal: Int = 50,
        showToisan: Bool = true,
        showPhonetics: Bool = true,
        autoPlayAudio: Bool = false
    ) throws -> FamilyMember {
        let member = FamilyMember(
            name: name,
            avatarEmoji: avatarEmoji,
            avatarBackgroundHex: avatarBackgroundHex,
            role: role,
            dailyXPGoal: dailyXPGoal,
            showToisan: showToisan,
            showPhonetics: showPhonetics,
            autoPlayAudio: autoPlayAudio
        )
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
                card.emoji = payload.emoji ?? card.emoji
                card.themeColorHex = payload.themeColor ?? card.themeColorHex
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
                    emoji: payload.emoji ?? "🌟",
                    themeColorHex: payload.themeColor ?? "#4F46E5",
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
            topic.isDownloadedOffline = SeedData.topics.contains { $0.id == topicId }
            try context.save()
        }
    }

    public func updateToisanRecording(card: Flashcard, filename: String) throws {
        card.toisanAudioFilename = filename
        try context.save()
    }

    // MARK: - Progress & Gamification

    private func progress(for member: FamilyMember, card: Flashcard) throws -> WordProgress {
        let memberId = member.id
        let cardId = card.id
        let descriptor = FetchDescriptor<WordProgress>(
            predicate: #Predicate { $0.memberId == memberId && $0.cardId == cardId }
        )
        if let existing = try context.fetch(descriptor).first {
            return existing
        }
        let entry = WordProgress(memberId: memberId, cardId: cardId, member: member, card: card)
        context.insert(entry)
        return entry
    }

    public func setBookmarked(_ saved: Bool, member: FamilyMember, card: Flashcard) throws {
        let entry = try progress(for: member, card: card)
        let previous = entry.isBookmarked
        entry.isBookmarked = saved
        do {
            try context.save()
        } catch {
            entry.isBookmarked = previous
            throw error
        }
    }

    @discardableResult
    public func recordPractice(
        member: FamilyMember,
        card: Flashcard,
        markMastered: Bool = false,
        now: Date = Date()
    ) throws -> Int {
        let progress = try progress(for: member, card: card)
        if markMastered && progress.isMastered { return 0 }
        progress.timesPracticed += 1
        if markMastered || progress.timesPracticed >= 3 {
            progress.isMastered = true
        }
        progress.lastReviewedDate = now

        let action: XPAction = markMastered ? .masterWord : .listenFullCard
        return try gamification.awardXP(action, to: member, now: now)
    }

    public func isCardMastered(member: FamilyMember, card: Flashcard) -> Bool {
        let cardId = card.id
        return (member.progressEntries ?? []).contains { $0.cardId == cardId && $0.isMastered }
    }

    public func masteredCount(for member: FamilyMember) throws -> Int {
        let memberId = member.id
        let allProgress = try context.fetch(FetchDescriptor<WordProgress>())
        return allProgress.filter { $0.memberId == memberId && $0.isMastered }.count
    }

    public func masteredCountByTopic(for member: FamilyMember) throws -> [(topic: Topic, mastered: Int, total: Int)] {
        let topics = try fetchTopics()
        let memberId = member.id
        let allProgress = try context.fetch(FetchDescriptor<WordProgress>())
        let masteredCardIds = Set(allProgress.filter { $0.memberId == memberId && $0.isMastered }.map(\.cardId))

        return topics.map { topic in
            let cards = topic.flashcards ?? []
            let mastered = cards.filter { masteredCardIds.contains($0.id) }.count
            return (topic: topic, mastered: mastered, total: cards.count)
        }
    }
}
