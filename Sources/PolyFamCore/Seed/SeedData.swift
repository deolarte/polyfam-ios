import Foundation

public enum SeedData {
    public struct SeedTopic: Sendable {
        public let id: String
        public let title: String
        public let iconName: String
        public let themeColorHex: String
        public let sortOrder: Int
    }

    public struct SeedCard: Sendable {
        public let id: String
        public let topicId: String
        public let imageAssetName: String
        public let emoji: String
        public let themeColorHex: String
        public let englishText: String
        public let englishPhonetic: String
        public let spanishText: String
        public let spanishPhonetic: String
        public let mandarinCharacters: String
        public let mandarinPinyin: String
        public let toisanCharacters: String
        public let toisanPhonetic: String
    }

    public static let defaultMembers: [(name: String, emoji: String, backgroundHex: String, role: FamilyRole)] = [
        ("Parent 1", "🦉", "#4F46E5", .adult),
        ("Parent 2", "🦊", "#EA580C", .adult),
        ("Little Learner", "🐼", "#10B981", .child),
    ]

    public static let bundledPacks: [PackBundlePayload] = loadBundledPacks()

    public static var topics: [SeedTopic] {
        bundledPacks.enumerated().map { index, pack in
            SeedTopic(
                id: pack.topicId,
                title: pack.title,
                iconName: pack.iconName,
                themeColorHex: pack.themeColor ?? "#4F46E5",
                sortOrder: pack.sortOrder ?? (index + 1)
            )
        }
    }

    public static var cards: [SeedCard] {
        bundledPacks.flatMap { pack in
            pack.cards.map { card in
                SeedCard(
                    id: card.id,
                    topicId: pack.topicId,
                    imageAssetName: card.imageAssetName,
                    emoji: card.emoji ?? "🌟",
                    themeColorHex: card.themeColor ?? pack.themeColor ?? "#4F46E5",
                    englishText: card.englishText,
                    englishPhonetic: card.englishPhonetic,
                    spanishText: card.spanishText,
                    spanishPhonetic: card.spanishPhonetic,
                    mandarinCharacters: card.mandarinCharacters,
                    mandarinPinyin: card.mandarinPinyin,
                    toisanCharacters: card.toisanCharacters ?? card.mandarinCharacters,
                    toisanPhonetic: card.toisanPhonetic ?? ""
                )
            }
        }
    }

    private static func loadBundledPacks() -> [PackBundlePayload] {
        let urlsFromSubdir = Bundle.module.urls(forResourcesWithExtension: "json", subdirectory: "SeedPacks") ?? []
        let urls = urlsFromSubdir.isEmpty
            ? (Bundle.module.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? [])
            : urlsFromSubdir

        let decoder = JSONDecoder()
        let decoded = urls
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .compactMap { url -> PackBundlePayload? in
                guard let data = try? Data(contentsOf: url) else { return nil }
                return try? decoder.decode(PackBundlePayload.self, from: data)
            }

        return decoded.sorted { ($0.sortOrder ?? 999) < ($1.sortOrder ?? 999) }
    }
}
