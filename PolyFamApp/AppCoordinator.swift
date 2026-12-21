import Foundation
import PolyFamCore
import SwiftUI

@MainActor
public final class AppCoordinator: ObservableObject {
    @Published public var selectedMember: FamilyMember?
    @Published public var isChildModeActive: Bool = false
    @Published public var toisanEnabled: Bool = true
    @Published public var manifestURLString: String

    public let repository: PolyFamRepository
    public let packManager: PackDownloadManager
    public let audioService: AudioService
    public let cloudKitAssets: CloudKitAssetSyncService

    public init(
        repository: PolyFamRepository,
        packManager: PackDownloadManager? = nil,
        audioService: AudioService? = nil,
        cloudKitAssets: CloudKitAssetSyncService? = nil
    ) {
        self.repository = repository
        self.packManager = packManager ?? PackDownloadManager()
        self.audioService = audioService ?? AudioService()
        self.cloudKitAssets = cloudKitAssets ?? CloudKitAssetSyncService()
        let configuredURL = Bundle.main.object(forInfoDictionaryKey: "POLYFAM_MANIFEST_URL") as? String
        self.manifestURLString = configuredURL ?? "https://example.com/polyfam-packs/manifest.json"
    }

    public func bootstrap() {
        do {
            try repository.seedIfNeeded()
            if selectedMember == nil {
                selectedMember = try repository.fetchFamilyMembers().first
            }
        } catch {
            print("PolyFam bootstrap error: \(error.localizedDescription)")
        }
    }

    public func selectMember(_ member: FamilyMember) {
        selectedMember = member
        isChildModeActive = (member.role == .child)
    }
}
