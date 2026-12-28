import AuthenticationServices
import PolyFamCore
import SwiftData
import SwiftUI

public struct ProfileSwitcherView: View {
    @ObservedObject var coordinator: AppCoordinator
    let onContinue: () -> Void

    @Query(sort: \FamilyMember.name) private var members: [FamilyMember]
    @State private var showAddMember = false
    @State private var editingMember: FamilyMember? = nil

    public init(coordinator: AppCoordinator, onContinue: @escaping () -> Void) {
        self.coordinator = coordinator
        self.onContinue = onContinue
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if coordinator.selectedMember == nil {
                    Text("Profiles").font(.title2.bold())
                } else {
                    SheetHeader(title: "Profiles")
                }
                Text("Choose who is learning today.").foregroundStyle(StudyStyle.muted)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 12)], spacing: 12) {
                    ForEach(members) { member in
                        let selected = coordinator.selectedMember?.id == member.id
                        Button {
                            coordinator.selectMember(member)
                            onContinue()
                        } label: {
                            VStack(spacing: 8) {
                                ProfileAvatar(member: member, size: 62)
                                Text(member.name).font(.subheadline.bold()).lineLimit(2)
                                Text(member.role.displayName).font(.caption).foregroundStyle(StudyStyle.muted)
                            }
                            .frame(maxWidth: .infinity, minHeight: 153)
                            .background(selected ? Color(hex: "#34304F") : StudyStyle.raised, in: RoundedRectangle(cornerRadius: 20))
                            .overlay(RoundedRectangle(cornerRadius: 20).stroke(selected ? StudyStyle.lavender : .clear))
                        }
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .overlay(alignment: .topTrailing) {
                            RoundButton(icon: "pencil", label: "Edit \(member.name)", size: 28, fill: .clear,
                                        color: StudyStyle.muted) { editingMember = member }
                        }
                    }
                    Button { showAddMember = true } label: {
                        VStack(spacing: 8) {
                            Image(systemName: "plus").font(.title2).foregroundStyle(StudyStyle.lavender)
                                .frame(width: 62, height: 62).background(Color(hex: "#413B64"), in: Circle())
                            Text("Add profile").font(.subheadline.bold())
                            Text("Family member").font(.caption).foregroundStyle(StudyStyle.muted)
                        }
                        .frame(maxWidth: .infinity, minHeight: 153)
                        .background(StudyStyle.raised, in: RoundedRectangle(cornerRadius: 20))
                    }
                }
                .buttonStyle(.plain)
                VStack(spacing: 12) {
                    SyncStatusPill(status: coordinator.authManager.syncStatus)
                    if coordinator.authManager.isSignedIn {
                        HStack(spacing: 10) {
                            Image(systemName: "person.badge.shield.checkmark.fill")
                                .foregroundStyle(.green)
                            Text(coordinator.authManager.displayName ?? "Signed in with Apple")
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Button("Sign Out", role: .destructive) {
                                coordinator.authManager.handleSignOut(repository: coordinator.repository)
                            }
                            .font(.caption)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .frame(maxWidth: 340)
                        .background(RoundedRectangle(cornerRadius: 12).fill(StudyStyle.surface))
                    } else {
                        SignInWithAppleButton(.signIn) { request in
                            request.requestedScopes = [.fullName, .email]
                        } onCompletion: { result in
                            coordinator.authManager.handleAuthorizationResult(
                                result,
                                activeMember: coordinator.selectedMember ?? members.first,
                                repository: coordinator.repository
                            )
                        }
                        .signInWithAppleButtonStyle(.white)
                        .frame(height: 48)
                        .frame(maxWidth: 320)
                    }

                    if let authError = coordinator.authManager.lastAuthError {
                        VStack(alignment: .leading, spacing: 8) {
                            Label(authError, systemImage: "exclamationmark.triangle.fill")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.orange)
                            Button("Continue Locally") {
                                onContinue()
                            }
                            .buttonStyle(StudyAction(fill: StudyStyle.lavender, color: StudyStyle.background))
                        }
                        .padding(12)
                        .frame(maxWidth: 320, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.orange.opacity(0.10)))
                    }

                    Text("Profiles are saved on this device. iCloud syncs progress across your own Apple devices.")
                        .font(.caption).foregroundStyle(StudyStyle.muted).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
            }
            .studySheet()
        }
        .presentationDetents([.large])
        .sheet(isPresented: $showAddMember) {
            ProfileEditorSheet(coordinator: coordinator)
        }
        .sheet(item: $editingMember) { member in
            ProfileEditorSheet(coordinator: coordinator, memberToEdit: member)
        }
        .onChange(of: coordinator.isChildModeActive) { _, child in
            if child { onContinue() }
        }
    }
}
