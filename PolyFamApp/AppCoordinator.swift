import Foundation
import PolyFamCore
import SwiftUI

@MainActor
public final class AppCoordinator: ObservableObject {
    @Published public var selectedMember: FamilyMember?
    @Published public var isChildModeActive: Bool = false
    @Published public var manifestURLString: String
    @Published public var activeXPToast: XPToastPayload?

    public let repository: PolyFamRepository
    public let packManager: PackDownloadManager
    public let audioService: AudioService
    public let cloudKitAssets: CloudKitAssetSyncService
    public let authManager: AuthManager

    public var toisanEnabled: Bool {
        get { selectedMember?.showToisan ?? true }
        set {
            selectedMember?.showToisan = newValue
            try? repository.context.save()
            objectWillChange.send()
        }
    }

    public var showPhonetics: Bool {
        get { selectedMember?.showPhonetics ?? true }
        set {
            selectedMember?.showPhonetics = newValue
            try? repository.context.save()
            objectWillChange.send()
        }
    }

    public var autoPlayAudio: Bool {
        get { selectedMember?.autoPlayAudio ?? false }
        set {
            selectedMember?.autoPlayAudio = newValue
            try? repository.context.save()
            objectWillChange.send()
        }
    }

    public init(
        repository: PolyFamRepository,
        packManager: PackDownloadManager? = nil,
        audioService: AudioService? = nil,
        cloudKitAssets: CloudKitAssetSyncService? = nil,
        authManager: AuthManager? = nil
    ) {
        self.repository = repository
        self.packManager = packManager ?? PackDownloadManager()
        self.audioService = audioService ?? AudioService()
        self.cloudKitAssets = cloudKitAssets ?? CloudKitAssetSyncService()
        self.authManager = authManager ?? AuthManager()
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
            print("Multilingual bootstrap error: \(error.localizedDescription)")
        }

        Task {
            await authManager.verifyCredentialStateOnLaunch(repository: repository)
            if let member = selectedMember {
                authManager.linkActiveMemberIfSignedIn(member, repository: repository)
            }
        }
    }

    public func selectMember(_ member: FamilyMember) {
        selectedMember = member
        isChildModeActive = (member.role == .child)
        authManager.linkActiveMemberIfSignedIn(member, repository: repository)
    }

    public func showXPToast(xp: Int, label: String) {
        let payload = XPToastPayload(xp: xp, label: label)
        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
            activeXPToast = payload
        }
        Task {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            if activeXPToast?.id == payload.id {
                withAnimation(.easeOut(duration: 0.25)) {
                    activeXPToast = nil
                }
            }
        }
    }
}

public struct XPToastPayload: Identifiable, Equatable {
    public let id = UUID()
    public let xp: Int
    public let label: String
}
