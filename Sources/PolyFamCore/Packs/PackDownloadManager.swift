import Combine
import CryptoKit
import Foundation

public enum PackDownloadError: Error, LocalizedError {
    case invalidManifestURL
    case checksumMismatch
    case missingCardsJSON

    public var errorDescription: String? {
        switch self {
        case .invalidManifestURL: return "The pack manifest URL is invalid."
        case .checksumMismatch: return "Downloaded pack failed SHA-256 verification."
        case .missingCardsJSON: return "Downloaded pack archive is missing cards.json."
        }
    }
}

@MainActor
public final class PackDownloadManager: NSObject, ObservableObject {
    @Published public private(set) var availablePacks: [RemotePackDescriptor] = []
    @Published public private(set) var downloadProgress: [String: Double] = [:]
    @Published public private(set) var activeDownloads: Set<String> = []
    @Published public private(set) var lastError: String?
    @Published public private(set) var isRefreshingManifest: Bool = false

    public let packsRootDirectory: URL
    public let recordingsDirectory: URL
    private let urlSession: URLSession

    public init(baseSupportDirectory: URL? = nil, urlSession: URLSession = .shared) {
        let fm = FileManager.default
        let supportRoot = baseSupportDirectory
            ?? fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fm.temporaryDirectory
        let appRoot = supportRoot.appendingPathComponent("PolyFam", isDirectory: true)
        self.packsRootDirectory = appRoot.appendingPathComponent("Packs", isDirectory: true)
        self.recordingsDirectory = appRoot.appendingPathComponent("Recordings", isDirectory: true)
        self.urlSession = urlSession
        super.init()

        try? fm.createDirectory(at: packsRootDirectory, withIntermediateDirectories: true)
        try? fm.createDirectory(at: recordingsDirectory, withIntermediateDirectories: true)
    }

    public func packDirectory(for topicId: String) -> URL {
        packsRootDirectory.appendingPathComponent(topicId, isDirectory: true)
    }

    public func isPackInstalledLocally(_ topicId: String) -> Bool {
        let cardsFile = packDirectory(for: topicId).appendingPathComponent("cards.json")
        return FileManager.default.fileExists(atPath: cardsFile.path)
    }

    public func localMediaURL(topicId: String, assetName: String) -> URL? {
        let candidate = packDirectory(for: topicId).appendingPathComponent(assetName)
        return FileManager.default.fileExists(atPath: candidate.path) ? candidate : nil
    }

    public func installedPackSizeLabel(for topicId: String) -> String {
        let bytes = localPackDiskBytes(for: topicId)
        return bytes > 0 ? ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file) : "Built-in fallback"
    }

    public func localRecordingURL(filename: String) -> URL {
        recordingsDirectory.appendingPathComponent(filename)
    }

    public func refreshManifest(from manifestURLString: String) async {
        guard let url = URL(string: manifestURLString), url.scheme?.hasPrefix("http") == true else {
            lastError = PackDownloadError.invalidManifestURL.localizedDescription
            return
        }
        isRefreshingManifest = true
        lastError = nil
        defer { isRefreshingManifest = false }

        do {
            let (data, _) = try await urlSession.data(from: url)
            let manifest = try JSONDecoder().decode(PackManifest.self, from: data)
            availablePacks = manifest.packs
        } catch {
            lastError = error.localizedDescription
        }
    }

    public func downloadAndInstall(pack: RemotePackDescriptor, repository: PolyFamRepository) async {
        activeDownloads.insert(pack.id)
        downloadProgress[pack.id] = 0.05
        lastError = nil

        defer {
            activeDownloads.remove(pack.id)
        }

        do {
            let (zipData, _) = try await urlSession.data(from: pack.downloadURL)
            downloadProgress[pack.id] = 0.55

            if let expectedSHA = pack.sha256?.lowercased(), !expectedSHA.isEmpty {
                let digest = SHA256.hash(data: zipData)
                let actualSHA = digest.map { String(format: "%02x", $0) }.joined()
                guard actualSHA == expectedSHA else {
                    throw PackDownloadError.checksumMismatch
                }
            }

            let destination = packDirectory(for: pack.id)
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try ZipExtractor.unzip(data: zipData, to: destination)
            downloadProgress[pack.id] = 0.85

            let cardsURL = destination.appendingPathComponent("cards.json")
            guard FileManager.default.fileExists(atPath: cardsURL.path) else {
                throw PackDownloadError.missingCardsJSON
            }
            let cardsData = try Data(contentsOf: cardsURL)
            let bundle = try JSONDecoder().decode(PackBundlePayload.self, from: cardsData)

            try repository.upsertRemotePack(
                topicId: bundle.topicId,
                title: bundle.title,
                iconName: bundle.iconName,
                version: bundle.version,
                remotePackURL: pack.downloadURL.absoluteString,
                cards: bundle.cards
            )
            downloadProgress[pack.id] = 1.0
        } catch {
            lastError = error.localizedDescription
            downloadProgress[pack.id] = nil
        }
    }

    public func deleteLocalPack(topicId: String, repository: PolyFamRepository) throws {
        let dir = packDirectory(for: topicId)
        if FileManager.default.fileExists(atPath: dir.path) {
            try FileManager.default.removeItem(at: dir)
        }
        downloadProgress[topicId] = nil
        try repository.markTopicRemovedOffline(topicId: topicId)
    }

    public func localPackDiskBytes(for topicId: String) -> Int64 {
        let dir = packDirectory(for: topicId)
        guard let enumerator = FileManager.default.enumerator(
            at: dir,
            includingPropertiesForKeys: [.fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else {
            return 0
        }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let size = try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                total += Int64(size)
            }
        }
        return total
    }
}
