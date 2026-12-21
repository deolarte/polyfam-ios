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
        XCTAssertEqual(topics.count, 2)
        XCTAssertEqual(topics.map(\.id), ["animals", "food"])

        let cards = try repo.fetchFlashcards()
        XCTAssertEqual(cards.count, 10)

        let members = try repo.fetchFamilyMembers()
        XCTAssertEqual(members.count, 3)

        let member = try XCTUnwrap(members.first)
        let card = try XCTUnwrap(cards.first)

        try repo.recordPractice(member: member, card: card)
        try repo.recordPractice(member: member, card: card)
        XCTAssertEqual(try repo.masteredCount(for: member), 0)

        try repo.recordPractice(member: member, card: card)
        XCTAssertEqual(try repo.masteredCount(for: member), 1)
        XCTAssertEqual(member.xpPoints, 30)
        XCTAssertEqual(member.currentStreak, 1)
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
