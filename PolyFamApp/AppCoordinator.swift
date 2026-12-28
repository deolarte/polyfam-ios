import Foundation
import PolyFamCore
import SwiftUI

@MainActor
public final class AppCoordinator: ObservableObject {
    public enum AppTab: Hashable {
        case study
        case family
        case packs
    }

    @Published public var selectedMember: FamilyMember?
    @Published public var isChildModeActive: Bool = false
    @Published public var manifestURLString: String
    @Published public var activeXPToast: XPToastPayload?
    @Published public var selectedTab: AppTab = .study
    @Published public var requestedStudyTopicID: String?
    var childTopicID: String?
    var studyTopicID: String?
    @Published var showProfiles = false
    @Published var showStudyOptions = false
    @Published var savedOnly = false
    @Published var unmasteredOnly = false
    @Published var showAllLanguages = false
    @Published var notice: String?

    func resetFilters() {
        savedOnly = false
        unmasteredOnly = false
    }

    func showNotice(_ message: String) {
        notice = message
        Task {
            try? await Task.sleep(for: .seconds(1.9))
            if notice == message { notice = nil }
        }
    }

    public let repository: PolyFamRepository
    public let packManager: PackDownloadManager
    public let audioService: AudioService
    public let cloudKitAssets: CloudKitAssetSyncService
    public let authManager: AuthManager

    public static let defaultManifestURL = "https://github.com/deolarte/polyfam-ios/releases/download/packs-latest/manifest.json"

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
        self.manifestURLString = configuredURL.flatMap { $0.isEmpty ? nil : $0 } ?? Self.defaultManifestURL
    }

    public func bootstrap() {
        do {
            try repository.seedIfNeeded()
            if selectedMember == nil {
                let members = try repository.fetchFamilyMembers()
                if let member = members.first(where: { $0.role == .adult }) ?? members.first {
                    selectMember(member)
                }
            }
        } catch {
            print("PolyFam bootstrap error: \(error.localizedDescription)")
        }

        Task {
            await authManager.verifyCredentialStateOnLaunch(repository: repository)
            if let member = selectedMember {
                authManager.linkActiveMemberIfSignedIn(member, repository: repository)
            }
        }
    }

    public func selectMember(_ member: FamilyMember) {
        if selectedMember?.id != member.id {
            resetFilters()
            studyTopicID = nil
            childTopicID = nil
            showAllLanguages = false
            audioService.stopAll()
        }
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

    public func openTopic(_ topicID: String) {
        resetFilters()
        requestedStudyTopicID = topicID
        selectedTab = .study
    }
}

public struct XPToastPayload: Identifiable, Equatable {
    public let id = UUID()
    public let xp: Int
    public let label: String
}
