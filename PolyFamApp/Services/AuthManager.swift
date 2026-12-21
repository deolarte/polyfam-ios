import AuthenticationServices
import CloudKit
import Foundation
import Observation
import PolyFamCore
import Security

public enum SyncStatus: String, Sendable {
    case synced = "Synced"
    case offline = "Offline"
    case localOnly = "Local Only"

    public var systemImage: String {
        switch self {
        case .synced: return "checkmark.icloud.fill"
        case .offline: return "icloud.slash.fill"
        case .localOnly: return "internaldrive.fill"
        }
    }
}

@MainActor
@Observable
public final class AuthManager {
    public private(set) var appleUserID: String?
    public private(set) var displayName: String?
    public private(set) var email: String?
    public private(set) var isSignedIn: Bool = false
    public private(set) var syncStatus: SyncStatus = .localOnly
    public private(set) var lastAuthError: String?

    private let keychainService = "com.polyfam.multilingual.auth"
    private let keychainAccount = "appleUserID"

    public init() {
        self.appleUserID = loadUserIDFromKeychain()
        self.isSignedIn = (self.appleUserID != nil)
    }

    // MARK: - Launch Verification

    public func verifyCredentialStateOnLaunch(repository: PolyFamRepository? = nil) async {
        guard let userID = loadUserIDFromKeychain() else {
            appleUserID = nil
            isSignedIn = false
            syncStatus = .localOnly
            return
        }

        appleUserID = userID
        isSignedIn = true

        let provider = ASAuthorizationAppleIDProvider()
        do {
            let state = try await provider.credentialState(forUserID: userID)

            switch state {
            case .authorized:
                isSignedIn = true
                await refreshCloudKitStatus()
            case .revoked, .notFound:
                handleSignOut(repository: repository)
            case .transferred:
                await refreshCloudKitStatus()
            @unknown default:
                await refreshCloudKitStatus()
            }
        } catch {
            // Keep offline usability if credential state check cannot reach Apple servers
            await refreshCloudKitStatus()
        }
    }

    // MARK: - Sign in with Apple

    public func handleAuthorizationResult(
        _ result: Result<ASAuthorization, Error>,
        activeMember: FamilyMember?,
        repository: PolyFamRepository
    ) {
        lastAuthError = nil
        switch result {
        case .success(let authorization):
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else {
                lastAuthError = "Invalid Apple ID credential."
                return
            }

            let userID = credential.user
            saveUserIDToKeychain(userID)
            appleUserID = userID
            isSignedIn = true

            if let fullName = credential.fullName {
                let formatted = PersonNameComponentsFormatter.localizedString(from: fullName, style: .default)
                if !formatted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    displayName = formatted
                }
            }
            if let email = credential.email, !email.isEmpty {
                self.email = email
            }

            if let member = activeMember {
                try? repository.linkAppleUser(member: member, appleUserID: userID)
            }

            Task {
                await refreshCloudKitStatus()
            }

        case .failure(let error):
            let nsError = error as NSError
            if nsError.code != ASAuthorizationError.canceled.rawValue {
                if nsError.domain == ASAuthorizationError.errorDomain,
                   nsError.code == 1000 {
                    lastAuthError = "Apple sign-in is unavailable for this build. You can continue locally; enable the Apple Sign In capability before shipping."
                } else {
                    lastAuthError = "Apple sign-in could not be completed. You can continue locally and try again later."
                }
            }
        }
    }

    public func linkActiveMemberIfSignedIn(_ member: FamilyMember, repository: PolyFamRepository) {
        guard let userID = appleUserID, isSignedIn else { return }
        if member.appleUserID != userID {
            try? repository.linkAppleUser(member: member, appleUserID: userID)
        }
    }

    public func handleSignOut(repository: PolyFamRepository? = nil) {
        deleteUserIDFromKeychain()
        appleUserID = nil
        displayName = nil
        email = nil
        isSignedIn = false
        syncStatus = .localOnly
        if let repository, let members = try? repository.fetchFamilyMembers() {
            for member in members where member.appleUserID != nil {
                member.appleUserID = nil
            }
            try? repository.context.save()
        }
    }

    // MARK: - CloudKit Account Status

    public func refreshCloudKitStatus() async {
        let containerID = (Bundle.main.object(forInfoDictionaryKey: "ICLOUD_CONTAINER_IDENTIFIER") as? String) ?? ""
        guard isSignedIn, !containerID.isEmpty, !containerID.contains("example") else {
            syncStatus = .localOnly
            return
        }
        do {
            let status = try await CKContainer(identifier: containerID).accountStatus()
            switch status {
            case .available:
                syncStatus = .synced
            case .noAccount, .restricted, .couldNotDetermine, .temporarilyUnavailable:
                syncStatus = .offline
            @unknown default:
                syncStatus = .offline
            }
        } catch {
            syncStatus = .offline
        }
    }

    // MARK: - Keychain Storage

    private func saveUserIDToKeychain(_ userID: String) {
        guard let data = userID.data(using: .utf8) else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
        ]
        SecItemDelete(query as CFDictionary)

        var attributes = query
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(attributes as CFDictionary, nil)
    }

    private func loadUserIDFromKeychain() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    private func deleteUserIDFromKeychain() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
        ]
        SecItemDelete(query as CFDictionary)
    }
}
