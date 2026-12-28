import PolyFamCore
import SwiftUI

public struct ProfileEditorSheet: View {
    @ObservedObject var coordinator: AppCoordinator
    let memberToEdit: FamilyMember?
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var selectedEmoji: String = "🐻"
    @State private var selectedColorHex: String = "#4F46E5"
    @State private var role: FamilyRole = .adult
    @State private var dailyXPGoal: Int = 50
    @State private var showToisan: Bool = true
    @State private var showPhonetics: Bool = true
    @State private var autoPlayAudio: Bool = false
    @State private var showDeleteConfirmation: Bool = false
    @State private var canDeleteProfile: Bool = false

    private let avatarChoices = [
        "🐻", "🐼", "🦊", "🦉", "🦁", "🐯",
        "🐰", "🐸", "🐧", "🐨", "🦄", "🐙",
        "🐣", "🦋", "🐢", "🐶", "🐱", "🐵",
    ]

    private let goalOptions = [20, 50, 100]

    public init(coordinator: AppCoordinator, memberToEdit: FamilyMember? = nil) {
        self.coordinator = coordinator
        self.memberToEdit = memberToEdit
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    TextField("Profile name", text: $name)
                        .font(.headline)
                        .padding(14)
                        .background(StudyStyle.raised, in: RoundedRectangle(cornerRadius: 12))
                    Picker("Role", selection: $role) {
                        ForEach(FamilyRole.allCases, id: \.self) { option in
                            Text(option.displayName).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                    VStack(spacing: 12) {
                        Text(selectedEmoji)
                            .font(.system(size: 40))
                            .frame(width: 72, height: 72)
                            .background(Color(hex: selectedColorHex).gradient, in: Circle())
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 8)], spacing: 8) {
                            ForEach(avatarChoices, id: \.self) { emoji in
                                Button {
                                    selectedEmoji = emoji
                                } label: {
                                    Text(emoji)
                                        .font(.title2)
                                        .frame(width: 44, height: 44)
                                        .background(StudyStyle.raised, in: Circle())
                                        .overlay(Circle().stroke(selectedEmoji == emoji ? StudyStyle.lavender : .clear, lineWidth: 2))
                                }
                                .accessibilityAddTraits(selectedEmoji == emoji ? .isSelected : [])
                            }
                            ForEach(Color.avatarPalette, id: \.self) { hex in
                                Button {
                                    selectedColorHex = hex
                                } label: {
                                    Circle().fill(Color(hex: hex))
                                        .frame(width: 29, height: 29)
                                        .overlay {
                                            if selectedColorHex == hex {
                                                Image(systemName: "checkmark").foregroundStyle(.white)
                                            }
                                        }
                                        .frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                }
                                .accessibilityLabel("Avatar color \(hex)")
                                .accessibilityAddTraits(selectedColorHex == hex ? .isSelected : [])
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    .studyPanel()
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Daily XP Goal").font(.headline)
                        Picker("Daily XP Goal", selection: $dailyXPGoal) {
                            ForEach(goalOptions, id: \.self) { goal in
                                Text("\(goal) XP").tag(goal)
                            }
                        }.pickerStyle(.segmented)
                        Divider()
                        Toggle("Show Toisan (Taishanese)", isOn: $showToisan)
                        Divider()
                        Toggle("Show IPA & Phonetic Guides", isOn: $showPhonetics)
                        Divider()
                        Toggle("Auto-Play Audio on New Card", isOn: $autoPlayAudio)
                    }
                    .tint(StudyStyle.violet)
                    .studyPanel()
                    Button(memberToEdit == nil ? "Add profile" : "Save changes", action: saveProfile)
                        .buttonStyle(StudyAction())
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    if memberToEdit != nil && canDeleteProfile {
                        Button("Delete Profile", role: .destructive) { showDeleteConfirmation = true }
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                }
                .padding(20)
                .frame(maxWidth: 500)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(StudyStyle.background)
            .tint(StudyStyle.lavender)
            .navigationTitle(memberToEdit == nil ? "Add Family Profile" : "Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }

            }
            .onAppear {
                if let member = memberToEdit {
                    name = member.name
                    selectedEmoji = member.avatarEmoji
                    selectedColorHex = member.avatarBackgroundHex
                    role = member.role
                    dailyXPGoal = member.dailyXPGoal
                    showToisan = member.showToisan
                    showPhonetics = member.showPhonetics
                    autoPlayAudio = member.autoPlayAudio
                    canDeleteProfile = ((try? coordinator.repository.fetchFamilyMembers().count) ?? 0) > 1
                }
            }
            .alert("Delete \(memberToEdit?.name ?? "Profile")?", isPresented: $showDeleteConfirmation) {
                Button("Delete", role: .destructive) {
                    deleteProfile()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently deletes this profile's progress on this device.")
            }
        }
        .preferredColorScheme(.dark)
        .presentationCornerRadius(29)
        .presentationDragIndicator(.visible)
    }

    private func saveProfile() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if let member = memberToEdit {
            member.name = trimmed
            member.avatarEmoji = selectedEmoji
            member.avatarBackgroundHex = selectedColorHex
            member.role = role
            member.dailyXPGoal = dailyXPGoal
            member.showToisan = showToisan
            member.showPhonetics = showPhonetics
            member.autoPlayAudio = autoPlayAudio
            try? coordinator.repository.context.save()
            if coordinator.selectedMember?.id == member.id {
                coordinator.selectMember(member)
            }
        } else if let created = try? coordinator.repository.addFamilyMember(
            name: trimmed,
            avatarEmoji: selectedEmoji,
            avatarBackgroundHex: selectedColorHex,
            role: role,
            dailyXPGoal: dailyXPGoal,
            showToisan: showToisan,
            showPhonetics: showPhonetics,
            autoPlayAudio: autoPlayAudio
        ) {
            coordinator.selectMember(created)
        }
        dismiss()
    }

    private func deleteProfile() {
        guard let member = memberToEdit else { return }
        let wasSelected = (coordinator.selectedMember?.id == member.id)
        coordinator.repository.context.delete(member)
        try? coordinator.repository.context.save()
        if wasSelected, let fallback = (try? coordinator.repository.fetchFamilyMembers())?.first {
            coordinator.selectMember(fallback)
        }
        dismiss()
    }
}
