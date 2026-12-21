import AuthenticationServices
import PolyFamCore
import SwiftData
import SwiftUI

public struct ProfileSwitcherView: View {
    @ObservedObject var coordinator: AppCoordinator
    let onContinue: () -> Void

    @Query(sort: \FamilyMember.name) private var members: [FamilyMember]
    @State private var showAddMember = false
    @State private var newName = ""
    @State private var newEmoji = "🐣"
    @State private var newRole: FamilyRole = .child

    public init(coordinator: AppCoordinator, onContinue: @escaping () -> Void) {
        self.coordinator = coordinator
        self.onContinue = onContinue
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                VStack(spacing: 8) {
                    Text("PolyFam")
                        .font(.largeTitle.bold())
                    Text("Choose who is learning today")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 24)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 16)], spacing: 16) {
                    ForEach(members) { member in
                        Button {
                            coordinator.selectMember(member)
                            onContinue()
                        } label: {
                            VStack(spacing: 10) {
                                Text(member.avatarEmoji)
                                    .font(.system(size: 52))
                                Text(member.name)
                                    .font(.headline)
                                Text(member.role.displayName)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                HStack(spacing: 6) {
                                    Label("\(member.xpPoints)", systemImage: "star.fill")
                                    Label("\(member.currentStreak)d", systemImage: "flame.fill")
                                }
                                .font(.caption2.bold())
                                .foregroundStyle(.orange)
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(RoundedRectangle(cornerRadius: 16).fill(Color(.secondarySystemBackground)))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)

                Spacer()

                VStack(spacing: 12) {
                    SignInWithAppleButton(.signIn) { request in
                        request.requestedScopes = [.fullName]
                    } onCompletion: { result in
                        if case .success(let auth) = result,
                           let credential = auth.credential as? ASAuthorizationAppleIDCredential,
                           let current = coordinator.selectedMember ?? members.first {
                            try? coordinator.repository.linkAppleUser(member: current, appleUserID: credential.user)
                        }
                    }
                    .signInWithAppleButtonStyle(.black)
                    .frame(height: 48)
                    .frame(maxWidth: 320)

                    Button {
                        showAddMember = true
                    } label: {
                        Label("Add Family Profile", systemImage: "person.badge.plus")
                    }
                    .buttonStyle(.bordered)
                }
                .padding(.bottom, 24)
            }
            .navigationTitle("Profiles")
            .sheet(isPresented: $showAddMember) {
                NavigationStack {
                    Form {
                        TextField("Profile Name", text: $newName)
                        TextField("Avatar Emoji", text: $newEmoji)
                        Picker("Role", selection: $newRole) {
                            ForEach(FamilyRole.allCases, id: \.self) { role in
                                Text(role.displayName).tag(role)
                            }
                        }
                    }
                    .navigationTitle("New Profile")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { showAddMember = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Save") {
                                let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !trimmed.isEmpty else { return }
                                if let created = try? coordinator.repository.addFamilyMember(
                                    name: trimmed,
                                    avatarEmoji: newEmoji.isEmpty ? "🐻" : newEmoji,
                                    role: newRole
                                ) {
                                    coordinator.selectMember(created)
                                }
                                newName = ""
                                showAddMember = false
                            }
                        }
                    }
                }
            }
        }
    }
}
