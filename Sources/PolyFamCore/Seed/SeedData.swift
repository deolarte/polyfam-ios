import Foundation

public enum SeedData {
    public struct SeedTopic: Sendable {
        public let id: String
        public let title: String
        public let iconName: String
        public let sortOrder: Int
    }

    public struct SeedCard: Sendable {
        public let id: String
        public let topicId: String
        public let imageAssetName: String
        public let englishText: String
        public let englishPhonetic: String
        public let spanishText: String
        public let spanishPhonetic: String
        public let mandarinCharacters: String
        public let mandarinPinyin: String
        public let toisanCharacters: String
        public let toisanPhonetic: String
    }

    public static let defaultMembers: [(name: String, emoji: String, role: FamilyRole)] = [
        ("Parent 1", "🦉", .adult),
        ("Parent 2", "🦊", .adult),
        ("Little Learner", "🐼", .child),
    ]

    public static let topics: [SeedTopic] = [
        SeedTopic(id: "animals", title: "Animals", iconName: "pawprint.fill", sortOrder: 1),
        SeedTopic(id: "food", title: "Food", iconName: "fork.knife", sortOrder: 2),
    ]

    public static let cards: [SeedCard] = [
        // MARK: - Animals (5 cards)
        SeedCard(
            id: "animals-dog",
            topicId: "animals",
            imageAssetName: "dog.fill",
            englishText: "Dog",
            englishPhonetic: "/dɔːɡ/",
            spanishText: "Perro",
            spanishPhonetic: "PEH-rroh",
            mandarinCharacters: "狗",
            mandarinPinyin: "gǒu",
            toisanCharacters: "狗",
            toisanPhonetic: "geu2"
        ),
        SeedCard(
            id: "animals-cat",
            topicId: "animals",
            imageAssetName: "cat.fill",
            englishText: "Cat",
            englishPhonetic: "/kæt/",
            spanishText: "Gato",
            spanishPhonetic: "GAH-toh",
            mandarinCharacters: "猫",
            mandarinPinyin: "māo",
            toisanCharacters: "貓",
            toisanPhonetic: "miau1"
        ),
        SeedCard(
            id: "animals-bird",
            topicId: "animals",
            imageAssetName: "bird.fill",
            englishText: "Bird",
            englishPhonetic: "/bɜːrd/",
            spanishText: "Pájaro",
            spanishPhonetic: "PAH-hah-roh",
            mandarinCharacters: "鸟",
            mandarinPinyin: "niǎo",
            toisanCharacters: "雀",
            toisanPhonetic: "ziak3"
        ),
        SeedCard(
            id: "animals-fish",
            topicId: "animals",
            imageAssetName: "fish.fill",
            englishText: "Fish",
            englishPhonetic: "/fɪʃ/",
            spanishText: "Pez",
            spanishPhonetic: "pehs",
            mandarinCharacters: "鱼",
            mandarinPinyin: "yú",
            toisanCharacters: "魚",
            toisanPhonetic: "ngui2"
        ),
        SeedCard(
            id: "animals-bear",
            topicId: "animals",
            imageAssetName: "teddybear.fill",
            englishText: "Bear",
            englishPhonetic: "/bɛər/",
            spanishText: "Oso",
            spanishPhonetic: "OH-soh",
            mandarinCharacters: "熊",
            mandarinPinyin: "xióng",
            toisanCharacters: "熊",
            toisanPhonetic: "hung2"
        ),

        // MARK: - Food (5 cards)
        SeedCard(
            id: "food-apple",
            topicId: "food",
            imageAssetName: "apple.logo",
            englishText: "Apple",
            englishPhonetic: "/ˈæp.əl/",
            spanishText: "Manzana",
            spanishPhonetic: "mahn-SAH-nah",
            mandarinCharacters: "苹果",
            mandarinPinyin: "píngguǒ",
            toisanCharacters: "蘋果",
            toisanPhonetic: "peng2 guo2"
        ),
        SeedCard(
            id: "food-rice",
            topicId: "food",
            imageAssetName: "takeoutbag.and.cup.and.straw.fill",
            englishText: "Rice",
            englishPhonetic: "/raɪs/",
            spanishText: "Arroz",
            spanishPhonetic: "ah-RROHS",
            mandarinCharacters: "米饭",
            mandarinPinyin: "mǐfàn",
            toisanCharacters: "飯",
            toisanPhonetic: "fan5"
        ),
        SeedCard(
            id: "food-water",
            topicId: "food",
            imageAssetName: "drop.fill",
            englishText: "Water",
            englishPhonetic: "/ˈwɔː.tər/",
            spanishText: "Agua",
            spanishPhonetic: "AH-gwah",
            mandarinCharacters: "水",
            mandarinPinyin: "shuǐ",
            toisanCharacters: "水",
            toisanPhonetic: "sui2"
        ),
        SeedCard(
            id: "food-milk",
            topicId: "food",
            imageAssetName: "cup.and.saucer.fill",
            englishText: "Milk",
            englishPhonetic: "/mɪlk/",
            spanishText: "Leche",
            spanishPhonetic: "LEH-cheh",
            mandarinCharacters: "牛奶",
            mandarinPinyin: "niúnǎi",
            toisanCharacters: "奶",
            toisanPhonetic: "nai1"
        ),
        SeedCard(
            id: "food-bread",
            topicId: "food",
            imageAssetName: "birthday.cake.fill",
            englishText: "Bread",
            englishPhonetic: "/brɛd/",
            spanishText: "Pan",
            spanishPhonetic: "pahn",
            mandarinCharacters: "面包",
            mandarinPinyin: "miànbāo",
            toisanCharacters: "麵包",
            toisanPhonetic: "men5 bau1"
        ),
    ]
}
