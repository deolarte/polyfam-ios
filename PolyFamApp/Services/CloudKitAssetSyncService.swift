import CloudKit
import Foundation

/// Syncs private family Toisan `.m4a` voice recordings via CloudKit `CKAsset`
/// in the user's private database so personal audio never enters the public Git repo.
@MainActor
public final class CloudKitAssetSyncService: ObservableObject {
    @Published public private(set) var lastSyncError: String?
    @Published public private(set) var isSyncing: Bool = false

    private let recordType = "ToisanVoiceRecording"
    private let containerIdentifier: String?

    public init(containerIdentifier: String? = Bundle.main.object(forInfoDictionaryKey: "ICLOUD_CONTAINER_IDENTIFIER") as? String) {
        self.containerIdentifier = containerIdentifier
    }

    private func privateDatabase() -> CKDatabase? {
        if let id = containerIdentifier, !id.isEmpty, !id.contains("example") {
            return CKContainer(identifier: id).privateCloudDatabase
        }
        return nil
    }

    public func uploadRecording(cardId: String, fileURL: URL) async {
        guard let db = privateDatabase() else { return }
        isSyncing = true
        lastSyncError = nil
        defer { isSyncing = false }

        let recordID = CKRecord.ID(recordName: "toisan-\(cardId)")
        let record = CKRecord(recordType: recordType, recordID: recordID)
        record["cardId"] = cardId as CKRecordValue
        record["updatedAt"] = Date() as CKRecordValue
        record["audioAsset"] = CKAsset(fileURL: fileURL)

        do {
            _ = try await db.save(record)
        } catch {
            lastSyncError = error.localizedDescription
        }
    }

    public func fetchRecordingIfAvailable(cardId: String, destinationURL: URL) async -> Bool {
        guard let db = privateDatabase() else { return false }
        let recordID = CKRecord.ID(recordName: "toisan-\(cardId)")
        do {
            let record = try await db.record(for: recordID)
            guard let asset = record["audioAsset"] as? CKAsset,
                  let assetURL = asset.fileURL else {
                return false
            }
            if FileManager.default.fileExists(atPath: destinationURL.path) {
                try FileManager.default.removeItem(at: destinationURL)
            }
            try FileManager.default.copyItem(at: assetURL, to: destinationURL)
            return true
        } catch {
            return false
        }
    }
}
