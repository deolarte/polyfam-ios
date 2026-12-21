import Foundation

public struct PackManifest: Codable, Sendable, Equatable {
    public let schemaVersion: Int
    public let updatedAt: String
    public let packs: [RemotePackDescriptor]

    public init(schemaVersion: Int = 1, updatedAt: String, packs: [RemotePackDescriptor]) {
        self.schemaVersion = schemaVersion
        self.updatedAt = updatedAt
        self.packs = packs
    }
}

public struct RemotePackDescriptor: Codable, Identifiable, Sendable, Equatable {
    public let id: String
    public let title: String
    public let iconName: String
    public let version: Int
    public let sizeBytes: Int64
    public let downloadURL: URL
    public let sha256: String?
    public let cardCount: Int

    public init(
        id: String,
        title: String,
        iconName: String,
        version: Int,
        sizeBytes: Int64,
        downloadURL: URL,
        sha256: String? = nil,
        cardCount: Int
    ) {
        self.id = id
        self.title = title
        self.iconName = iconName
        self.version = version
        self.sizeBytes = sizeBytes
        self.downloadURL = downloadURL
        self.sha256 = sha256
        self.cardCount = cardCount
    }

    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
}

public struct PackCardPayload: Codable, Sendable, Equatable {
    public let id: String
    public let imageAssetName: String
    public let emoji: String?
    public let themeColor: String?
    public let englishText: String
    public let englishPhonetic: String
    public let spanishText: String
    public let spanishPhonetic: String
    public let mandarinCharacters: String
    public let mandarinPinyin: String
    public let toisanCharacters: String?
    public let toisanPhonetic: String?
    public let toisanAudioFilename: String?

    public init(
        id: String,
        imageAssetName: String,
        emoji: String? = nil,
        themeColor: String? = nil,
        englishText: String,
        englishPhonetic: String,
        spanishText: String,
        spanishPhonetic: String,
        mandarinCharacters: String,
        mandarinPinyin: String,
        toisanCharacters: String? = nil,
        toisanPhonetic: String? = nil,
        toisanAudioFilename: String? = nil
    ) {
        self.id = id
        self.imageAssetName = imageAssetName
        self.emoji = emoji
        self.themeColor = themeColor
        self.englishText = englishText
        self.englishPhonetic = englishPhonetic
        self.spanishText = spanishText
        self.spanishPhonetic = spanishPhonetic
        self.mandarinCharacters = mandarinCharacters
        self.mandarinPinyin = mandarinPinyin
        self.toisanCharacters = toisanCharacters
        self.toisanPhonetic = toisanPhonetic
        self.toisanAudioFilename = toisanAudioFilename
    }
}

public struct PackBundlePayload: Codable, Sendable, Equatable {
    public let topicId: String
    public let title: String
    public let iconName: String
    public let version: Int
    public let sortOrder: Int?
    public let themeColor: String?
    public let cards: [PackCardPayload]

    public init(
        topicId: String,
        title: String,
        iconName: String,
        version: Int,
        sortOrder: Int? = nil,
        themeColor: String? = nil,
        cards: [PackCardPayload]
    ) {
        self.topicId = topicId
        self.title = title
        self.iconName = iconName
        self.version = version
        self.sortOrder = sortOrder
        self.themeColor = themeColor
        self.cards = cards
    }
}
