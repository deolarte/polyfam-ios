import PolyFamCore
import SwiftUI

public struct ProfileEditorSheet: View {
    @ObservedObject var coordinator: AppCoordinator
    let memberToEdit: FamilyMember?
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var selectedEmoji: String = "🐻"
    @State private var selectedColorHex: String = "#4F46E5"
    @State private var role: FamilyRole = .child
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
            Form {
                Section {
                    HStack {
                        Spacer()
                        ZStack {
                            Circle()
                                .fill(Color(hex: selectedColorHex).gradient)
                                .frame(width: 92, height: 92)
                                .shadow(color: Color(hex: selectedColorHex).opacity(0.35), radius: 10, y: 4)
                            Text(selectedEmoji)
                                .font(.system(size: 48))
                        }
                        Spacer()
                    }
                    .listRowBackground(Color.clear)

                    TextField("Profile Name", text: $name)
                        .font(.headline)
                }

                Section("Choose Avatar") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 46), spacing: 10)], spacing: 10) {
                        ForEach(avatarChoices, id: \.self) { emoji in
                            Button {
                                selectedEmoji = emoji
                            } label: {
                                Text(emoji)
                                    .font(.title2)
                                    .frame(width: 44, height: 44)
                                    .background(
                                        Circle()
                                            .fill(selectedEmoji == emoji ? Color(hex: selectedColorHex).opacity(0.22) : Color(.tertiarySystemFill))
                                    )
                                    .overlay(
                                        Circle()
                                            .strokeBorder(selectedEmoji == emoji ? Color(hex: selectedColorHex) : .clear, lineWidth: 2)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)

                    HStack(spacing: 12) {
                        ForEach(Color.avatarPalette, id: \.self) { hex in
                            Button {
                                selectedColorHex = hex
                            } label: {
                                Circle()
                                    .fill(Color(hex: hex))
                                    .frame(width: 28, height: 28)
                                    .overlay(
                                        Image(systemName: "checkmark")
                                            .font(.caption.bold())
                                            .foregroundStyle(.white)
                                            .opacity(selectedColorHex == hex ? 1 : 0)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                }

                Section("Role & Daily Goal") {
                    Picker("Role", selection: $role) {
                        ForEach(FamilyRole.allCases, id: \.self) { option in
                            Text(option.displayName).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Daily XP Goal")
                            Spacer()
                            Text("\(dailyXPGoal) XP / day")
                                .font(.subheadline.bold())
                                .foregroundStyle(.indigo)
                        }
                        Picker("Daily XP Goal", selection: $dailyXPGoal) {
                            ForEach(goalOptions, id: \.self) { goal in
                                Text("\(goal) XP").tag(goal)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                }

                Section("Language & Audio Settings") {
                    Toggle("Show Toisan (Taishanese)", isOn: $showToisan)
                    Toggle("Show IPA & Phonetic Guides", isOn: $showPhonetics)
                    Toggle("Auto-Play Audio on New Card", isOn: $autoPlayAudio)
                }

                if memberToEdit != nil && canDeleteProfile {
                    Section {
                        Button(role: .destructive) {
                            showDeleteConfirmation = true
                        } label: {
                            Label("Delete Profile", systemImage: "trash")
                                .frame(maxWidth: .infinity, alignment: .center)
                        }
                    } footer: {
                        Text("Removes this profile and its local XP and word progress from this device.")
                    }
                }
            }
            .navigationTitle(memberToEdit == nil ? "New Profile" : "Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        saveProfile()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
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
