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
        NavigationStack {
            VStack(spacing: 20) {
                VStack(spacing: 8) {
                        Text("PolyFam")
                        .font(.largeTitle.bold())
                    Text("Choose who is learning today")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    SyncStatusPill(status: coordinator.authManager.syncStatus)
                }
                .padding(.top, 16)

                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 16)], spacing: 16) {
                        ForEach(members) { member in
                            ZStack(alignment: .topTrailing) {
                                Button {
                                    coordinator.selectMember(member)
                                    onContinue()
                                } label: {
                                    VStack(spacing: 10) {
                                        ZStack {
                                            Circle()
                                                .fill(Color(hex: member.avatarBackgroundHex).gradient)
                                                .frame(width: 68, height: 68)
                                            Text(member.avatarEmoji)
                                                .font(.system(size: 36))
                                        }
                                        Text(member.name)
                                            .font(.headline)
                                            .lineLimit(1)
                                        Text(member.role.displayName)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        HStack(spacing: 8) {
                            Label("\(coordinator.repository.gamification.currentWeeklyXP(for: member))", systemImage: "star.fill")
                                            Label("\(member.currentStreak)d", systemImage: "flame.fill")
                                        }
                                        .font(.caption2.bold())
                                        .foregroundStyle(.orange)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding()
                                    .background(RoundedRectangle(cornerRadius: 18).fill(Color(.secondarySystemBackground)))
                                }
                                .buttonStyle(.plain)

                                Button {
                                    editingMember = member
                                } label: {
                                    Image(systemName: "pencil.circle.fill")
                                        .font(.title3)
                                        .foregroundStyle(.secondary)
                                        .padding(8)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.horizontal)
                }

                VStack(spacing: 12) {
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
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemBackground)))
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
                        .signInWithAppleButtonStyle(.black)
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
                            .buttonStyle(.borderedProminent)
                            .tint(.indigo)
                        }
                        .padding(12)
                        .frame(maxWidth: 320, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.orange.opacity(0.10)))
                    }

                    Button {
                        showAddMember = true
                    } label: {
                        Label("Add Family Profile", systemImage: "person.badge.plus")
                    }
                    .buttonStyle(.bordered)

                    Text("Profiles are saved on this device for your household. iCloud syncs progress across your own Apple devices—never shared with other Apple IDs.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 320)
                }
                .padding(.bottom, 20)
            }
            .navigationTitle("Profiles")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showAddMember) {
                ProfileEditorSheet(coordinator: coordinator)
            }
            .sheet(item: $editingMember) { member in
                ProfileEditorSheet(coordinator: coordinator, memberToEdit: member)
            }
        }
    }
}
