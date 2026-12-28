import Foundation
import SwiftData
import XCTest
@testable import PolyFamCore

@MainActor
final class PolyFamCoreTests: XCTestCase {
    func testSeedAndPracticeProgress() throws {
        let container = try PolyFamSchema.makeModelContainer(inMemory: true)
        let repo = PolyFamRepository(context: container.mainContext)

        try repo.seedIfNeeded()
        // Idempotent second call
        try repo.seedIfNeeded()

        let topics = try repo.fetchTopics()
        XCTAssertEqual(topics.count, 8)

        let cards = try repo.fetchFlashcards()
        XCTAssertGreaterThanOrEqual(cards.count, 150)

        let members = try repo.fetchFamilyMembers()
        XCTAssertEqual(members.count, 3)

        let member = try XCTUnwrap(members.first)
        let card = try XCTUnwrap(cards.first)

        try repo.recordPractice(member: member, card: card)
        try repo.recordPractice(member: member, card: card)
        XCTAssertEqual(try repo.masteredCount(for: member), 0)

        try repo.recordPractice(member: member, card: card)
        XCTAssertEqual(try repo.masteredCount(for: member), 1)
        XCTAssertEqual(member.xpPoints, 15) // 3 * +5 XP listen
        XCTAssertEqual(member.currentStreak, 1)

        // Explicit master awards +15 XP
        let secondCard = cards[1]
        let earned = try repo.recordPractice(member: member, card: secondCard, markMastered: true)
        XCTAssertEqual(earned, 15)
        XCTAssertEqual(member.xpPoints, 30)
        XCTAssertEqual(try repo.masteredCount(for: member), 2)
    }

    func testBookmarksArePerProfileAndIndependentOfMastery() throws {
        let container = try PolyFamSchema.makeModelContainer(inMemory: true)
        let repo = PolyFamRepository(context: container.mainContext)
        try repo.seedIfNeeded()
        let members = try repo.fetchFamilyMembers()
        let member = members[0]
        let card = try XCTUnwrap(try repo.fetchFlashcards().first)

        try repo.setBookmarked(true, member: member, card: card)
        let reader = ModelContext(container)
        let entries = try reader.fetch(FetchDescriptor<WordProgress>())
        XCTAssertEqual(entries.count, 1)
        XCTAssertTrue(entries[0].isBookmarked)
        XCTAssertEqual(entries[0].timesPracticed, 0)
        XCTAssertEqual(member.xpPoints, 0)
        XCTAssertFalse(repo.isCardMastered(member: members[1], card: card))

        try repo.recordPractice(member: member, card: card, markMastered: true)
        XCTAssertEqual(try repo.recordPractice(member: member, card: card, markMastered: true), 0)
        XCTAssertEqual(member.xpPoints, 15)
        XCTAssertEqual(member.progressEntries?.first?.isBookmarked, true)
        try repo.setBookmarked(false, member: member, card: card)
        XCTAssertEqual(member.progressEntries?.first?.isBookmarked, false)
        XCTAssertTrue(repo.isCardMastered(member: member, card: card))
        XCTAssertEqual(member.progressEntries?.count, 1)
        XCTAssertTrue(members[1].progressEntries?.isEmpty == true)
    }

    func testRemovingHDMediaKeepsBundledTopicsAvailableOffline() throws {
        let container = try PolyFamSchema.makeModelContainer(inMemory: true)
        let repo = PolyFamRepository(context: container.mainContext)
        try repo.seedIfNeeded()
        let topic = try XCTUnwrap(try repo.fetchTopics().first)
        try repo.markTopicRemovedOffline(topicId: topic.id)
        XCTAssertTrue(try repo.fetchTopics(downloadedOnly: true).contains { $0.id == topic.id })
        let cards = try repo.fetchFlashcards(topicId: topic.id)
        XCTAssertFalse(cards.isEmpty)
    }

    func testGamificationEngineXPBadgesAndQuiz() throws {
        let container = try PolyFamSchema.makeModelContainer(inMemory: true)
        let repo = PolyFamRepository(context: container.mainContext)
        try repo.seedIfNeeded()

        let member = try XCTUnwrap(try repo.fetchFamilyMembers().first)
        let engine = repo.gamification

        let recordXP = try engine.awardXP(.recordToisanPronunciation, to: member)
        XCTAssertEqual(recordXP, 25)
        XCTAssertEqual(member.toisanRecordingsCount, 1)

        let quizXP = try engine.awardXP(.completeQuiz(correctCount: 5, totalCount: 5), to: member)
        XCTAssertEqual(quizXP, 50) // 30 + (5 * 4)
        XCTAssertEqual(member.quizzesCompleted, 1)
        XCTAssertEqual(engine.currentDailyXP(for: member), 75)
        XCTAssertEqual(engine.currentWeeklyXP(for: member), 75)
        XCTAssertEqual(engine.dailyGoalProgress(for: member), 1.0)

        let badges = engine.badges(for: member, masteredCount: 10)
        let first10 = badges.first(where: { $0.id == "first-10-words" })
        let toisan = badges.first(where: { $0.id == "toisan-contributor" })
        let goal = badges.first(where: { $0.id == "daily-goal" })
        XCTAssertEqual(first10?.isUnlocked, true)
        XCTAssertEqual(toisan?.isUnlocked, true)
        XCTAssertEqual(goal?.isUnlocked, true)

        let cards = try repo.fetchFlashcards()
        let quiz = GamificationEngine.generateQuiz(from: cards, count: 5, includeToisan: true)
        XCTAssertEqual(quiz.count, 5)
        for q in quiz {
            XCTAssertEqual(q.choices.count, 4)
            XCTAssertTrue(q.choices.contains(where: { $0.id == q.targetCard.id }))
        }
    }

    func testXPEventLedgerKeepsTotalDailyAndWeeklyInSync() throws {
        let container = try PolyFamSchema.makeModelContainer(inMemory: true)
        let repo = PolyFamRepository(context: container.mainContext)
        try repo.seedIfNeeded()
        let member = try XCTUnwrap(try repo.fetchFamilyMembers().first)
        let now = Date(timeIntervalSince1970: 1_800_000_000)

        _ = try repo.gamification.awardXP(.listenFullCard, to: member, now: now)
        _ = try repo.gamification.awardXP(.recordToisanPronunciation, to: member, now: now)

        XCTAssertEqual(member.totalXP, 30)
        XCTAssertEqual(repo.gamification.currentDailyXP(for: member, now: now), member.totalXP)
        XCTAssertEqual(repo.gamification.currentWeeklyXP(for: member, now: now), member.totalXP)
        XCTAssertEqual(try repo.fetchXPEvents(for: member).map(\.points).reduce(0, +), member.totalXP)
    }

    func testLeaderboardTieBreaksByMasteredThenStreak() throws {
        let container = try PolyFamSchema.makeModelContainer(inMemory: true)
        let context = container.mainContext
        let first = FamilyMember(name: "Parent 1", currentStreak: 2)
        let second = FamilyMember(name: "Parent 2", currentStreak: 7)
        let third = FamilyMember(name: "Little Learner", currentStreak: 1)
        context.insert(first)
        context.insert(second)
        context.insert(third)

        let ranked = GamificationEngine.rankMembers(
            [first, second, third],
            primaryScore: { _ in 100 },
            wordsMastered: { member in member.id == first.id ? 1 : (member.id == second.id ? 2 : 2) }
        )
        XCTAssertEqual(ranked.map(\.name), ["Parent 2", "Little Learner", "Parent 1"])
    }

    func testSeedArtworkHasUniqueAuditedFallbacks() throws {
        XCTAssertEqual(SeedData.cards.count, 152)
        let emojis = SeedData.cards.map(\.emoji)
        XCTAssertEqual(Set(emojis).count, emojis.count, "Duplicate emoji detected: \(emojis.sorted())")

        let bbq = try XCTUnwrap(SeedData.cards.first(where: { $0.id == "food-bbq-pork-bun" }))
        XCTAssertEqual(bbq.emoji, "🥮")
        XCTAssertNotEqual(bbq.emoji, "🥯")

        // Verify specific mismatches are corrected
        let shrimpDumpling = try XCTUnwrap(SeedData.cards.first(where: { $0.id == "food-shrimp-dumpling" }))
        XCTAssertEqual(shrimpDumpling.emoji, "🦐", "Shrimp dumpling should use 🦐 not 🍤 (fried shrimp)")

        let foodFish = try XCTUnwrap(SeedData.cards.first(where: { $0.id == "food-fish" }))
        XCTAssertEqual(foodFish.emoji, "🐡", "Food/Fish should use 🐡 not 🐠 (clownfish)")

        let homeTable = try XCTUnwrap(SeedData.cards.first(where: { $0.id == "home-table" }))
        XCTAssertEqual(homeTable.emoji, "🍴", "Table should use 🍴 not 🪑 (chair)")

        let pajamas = try XCTUnwrap(SeedData.cards.first(where: { $0.id == "bc-pajamas" }))
        XCTAssertEqual(pajamas.emoji, "👘", "Pajamas should use 👘 (garment) not 🛌 (person in bed)")

        let thirsty = try XCTUnwrap(SeedData.cards.first(where: { $0.id == "greet-im-thirsty" }))
        XCTAssertEqual(thirsty.emoji, "🥤", "I'm thirsty should use 🥤 not 🫗 (pouring action)")
    }

    func testManifestDecoding() throws {
        let json = """
        {
          "schemaVersion": 1,
          "updatedAt": "2026-12-21T00:00:00Z",
          "packs": [
            {
              "id": "animals",
              "title": "Animals",
              "iconName": "pawprint.fill",
              "version": 1,
              "sizeBytes": 1024,
              "downloadURL": "https://example.com/animals-v1.zip",
              "cardCount": 5
            }
          ]
        }
        """
        let manifest = try JSONDecoder().decode(PackManifest.self, from: Data(json.utf8))
        XCTAssertEqual(manifest.packs.count, 1)
        XCTAssertEqual(manifest.packs[0].id, "animals")
        XCTAssertEqual(manifest.packs[0].cardCount, 5)
    }

    func testZipExtractorStoredEntryAndPathTraversalGuard() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let validZip = makeSingleStoredZip(filename: "cards.json", payload: Data("{\"ok\":true}".utf8))
        try ZipExtractor.unzip(data: validZip, to: tempDir)
        let extracted = try Data(contentsOf: tempDir.appendingPathComponent("cards.json"))
        XCTAssertEqual(String(data: extracted, encoding: .utf8), "{\"ok\":true}")

        let evilZip = makeSingleStoredZip(filename: "../evil.txt", payload: Data("bad".utf8))
        XCTAssertThrowsError(try ZipExtractor.unzip(data: evilZip, to: tempDir))
    }

    private func makeSingleStoredZip(filename: String, payload: Data) -> Data {
        let nameData = Data(filename.utf8)
        var localHeader = Data()
        localHeader.appendUInt32(0x04034B50)
        localHeader.appendUInt16(20) // version
        localHeader.appendUInt16(0)  // flags
        localHeader.appendUInt16(0)  // method STORED
        localHeader.appendUInt16(0)  // mod time
        localHeader.appendUInt16(0)  // mod date
        localHeader.appendUInt32(0)  // crc32 (unchecked in extractor)
        localHeader.appendUInt32(UInt32(payload.count))
        localHeader.appendUInt32(UInt32(payload.count))
        localHeader.appendUInt16(UInt16(nameData.count))
        localHeader.appendUInt16(0)  // extra length
        localHeader.append(nameData)
        localHeader.append(payload)

        let cdOffset = localHeader.count
        var centralDir = Data()
        centralDir.appendUInt32(0x02014B50)
        centralDir.appendUInt16(20)
        centralDir.appendUInt16(20)
        centralDir.appendUInt16(0)
        centralDir.appendUInt16(0)
        centralDir.appendUInt16(0)
        centralDir.appendUInt16(0)
        centralDir.appendUInt32(0)
        centralDir.appendUInt32(UInt32(payload.count))
        centralDir.appendUInt32(UInt32(payload.count))
        centralDir.appendUInt16(UInt16(nameData.count))
        centralDir.appendUInt16(0)
        centralDir.appendUInt16(0)
        centralDir.appendUInt16(0)
        centralDir.appendUInt16(0)
        centralDir.appendUInt32(0)
        centralDir.appendUInt32(0) // local header offset
        centralDir.append(nameData)

        var eocd = Data()
        eocd.appendUInt32(0x06054B50)
        eocd.appendUInt16(0)
        eocd.appendUInt16(0)
        eocd.appendUInt16(1)
        eocd.appendUInt16(1)
        eocd.appendUInt32(UInt32(centralDir.count))
        eocd.appendUInt32(UInt32(cdOffset))
        eocd.appendUInt16(0)

        return localHeader + centralDir + eocd
    }
}

private extension Data {
    mutating func appendUInt16(_ value: UInt16) {
        var le = value.littleEndian
        append(Data(bytes: &le, count: 2))
    }

    mutating func appendUInt32(_ value: UInt32) {
        var le = value.littleEndian
        append(Data(bytes: &le, count: 4))
    }
}
