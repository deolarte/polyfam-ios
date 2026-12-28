import PolyFamCore
import SwiftData
import SwiftUI

@main
struct PolyFamApp: App {
    private let modelContainer: ModelContainer
    @StateObject private var coordinator: AppCoordinator

    init() {
        let cloudKitEnabled = (Bundle.main.object(forInfoDictionaryKey: "ICLOUD_CONTAINER_IDENTIFIER") as? String)
            .map { !$0.isEmpty && !$0.contains("example") } ?? false
        let container: ModelContainer
        do {
            container = try PolyFamSchema.makeModelContainer(inMemory: false, cloudKitEnabled: cloudKitEnabled)
        } catch {
            // Safe fallback if CloudKit container isn't provisioned yet in Simulator
            container = try! PolyFamSchema.makeModelContainer(inMemory: false, cloudKitEnabled: false)
        }
        self.modelContainer = container
        let repo = PolyFamRepository(context: container.mainContext)
        _coordinator = StateObject(wrappedValue: AppCoordinator(repository: repo))
    }

    var body: some Scene {
        WindowGroup {
            RootContentView(coordinator: coordinator)
                .modelContainer(modelContainer)
                .onAppear {
                    coordinator.bootstrap()
                }
        }
    }
}

private struct RootContentView: View {
    @ObservedObject var coordinator: AppCoordinator
    @State private var settings = false
    @ObservedObject private var audio: AudioService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
        self.audio = coordinator.audioService
    }

    var body: some View {
        Group {
            if let member = coordinator.selectedMember {
                if coordinator.isChildModeActive {
                    ChildModeView(coordinator: coordinator, member: member)
                } else {
                    main(member)
                }
            } else {
                ProfileSwitcherView(coordinator: coordinator) {}
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(StudyStyle.backdrop.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .tint(StudyStyle.lavender)
        .overlay(alignment: .bottom) {
            if let toast = coordinator.activeXPToast {
                notice("✨ +\(toast.xp) XP · \(toast.label)")
            } else if let message = coordinator.notice {
                notice(message)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: coordinator.activeXPToast)
        .sheet(isPresented: $coordinator.showProfiles) {
            ProfileSwitcherView(coordinator: coordinator) { coordinator.showProfiles = false }
        }
        .sheet(isPresented: $settings) {
            SettingsSheet(coordinator: coordinator)
        }
        .sheet(isPresented: $coordinator.showStudyOptions) {
            StudyOptionsSheet(coordinator: coordinator)
        }
    }

    private func notice(_ text: String) -> some View {
        Text(text).font(.subheadline.bold())
            .padding(.horizontal, 18).padding(.vertical, 12)
            .background(StudyStyle.raised, in: Capsule())
            .shadow(radius: 10)
            .padding(.bottom, 86)
            .padding(.horizontal)
            .allowsHitTesting(false)
    }

    private func main(_ member: FamilyMember) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                Button {
                    coordinator.showProfiles = true
                } label: {
                    HStack(spacing: 11) {
                        ProfileAvatar(member: member)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Learning as").font(.caption).foregroundStyle(StudyStyle.muted)
                            HStack(spacing: 5) {
                                Text(member.name).font(.headline).lineLimit(1).minimumScaleFactor(0.75)
                                Image(systemName: "chevron.down").font(.caption.bold()).foregroundStyle(StudyStyle.muted)
                            }
                        }
                    }
                }
                .accessibilityHint("Switch profiles")
                Spacer(minLength: 0)
                Button {
                    coordinator.selectedTab = .family
                } label: {
                    Text("🔥 \(member.currentStreak) \(member.currentStreak == 1 ? "day" : "days")")
                        .font(.subheadline.bold()).foregroundStyle(StudyStyle.gold)
                        .padding(.horizontal, 11).frame(minHeight: 39)
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .background(Color(hex: "#382A25"), in: Capsule())
                        .frame(minHeight: 44)
                }
                .accessibilityHint("Show family progress")
                RoundButton(icon: "gearshape", label: "Settings") { settings = true }
            }
            .buttonStyle(.plain)
            .disabled(audio.isRecording)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .frame(minHeight: 74)

            switch coordinator.selectedTab {
            case .study:
                FlashcardStudyView(coordinator: coordinator).id(member.id)
            case .family:
                LeaderboardView(coordinator: coordinator)
            case .packs:
                OfflinePacksView(coordinator: coordinator)
            }
        }
        .frame(maxWidth: 500)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack(spacing: 3) {
                tab(.study, "Study", "rectangle.stack")
                tab(.family, "Family", "trophy")
                tab(.packs, "Packs", "arrow.down.to.line")
            }
            .disabled(audio.isRecording)
            .padding(5)
            .background(Color(hex: "#262530"), in: Capsule())
            .overlay(Capsule().stroke(StudyStyle.border))
            .shadow(color: .black.opacity(0.25), radius: 12, y: 6)
            .frame(maxWidth: 350)
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .background(LinearGradient(colors: [.clear, StudyStyle.background], startPoint: .top, endPoint: .center))
        }
    }

    private func tab(_ tab: AppCoordinator.AppTab, _ title: String, _ icon: String) -> some View {
        let selected = coordinator.selectedTab == tab
        return Button {
            coordinator.selectedTab = tab
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.title3)
                Text(title).font(.caption2.weight(.semibold))
            }
            .foregroundStyle(selected ? StudyStyle.lavender : StudyStyle.muted)
            .frame(maxWidth: .infinity, minHeight: 53)
            .background(selected ? Color(hex: "#3D375F") : .clear, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct SettingsSheet: View {
    @ObservedObject var coordinator: AppCoordinator
    @Environment(\.dismiss) private var dismiss
    @State private var edit = false
    @State private var profiles = false
    @State private var options = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                SheetHeader(title: "Settings")
                VStack(spacing: 0) {
                    if let member = coordinator.selectedMember {
                        Button {
                            profiles = true
                        } label: {
                            HStack {
                                ProfileAvatar(member: member, size: 40)
                                VStack(alignment: .leading) {
                                    Text(member.name).bold()
                                    Text("Switch profile").font(.caption).foregroundStyle(StudyStyle.muted)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                            }.padding(.vertical, 10)
                        }
                        Divider()
                        row("Edit profile") { edit = true }
                        Divider()
                    }
                    row("Study options") {
                        options = true
                    }
                    Divider()
                    row("Offline Packs") {
                        dismiss()
                        coordinator.selectedTab = .packs
                    }
                    Divider()
                    HStack {
                        Text("iCloud Sync Status")
                        Spacer()
                        SyncStatusPill(status: coordinator.authManager.syncStatus)
                    }.padding(.vertical, 14)
                }
                .buttonStyle(.plain)
                .studyPanel()
            }
            .studySheet()
        }
        .presentationDetents([.medium, .large])
        .onChange(of: coordinator.isChildModeActive) { _, child in
            if child { dismiss() }
        }
        .sheet(isPresented: $profiles) {
            ProfileSwitcherView(coordinator: coordinator) {
                profiles = false
                dismiss()
            }
        }
        .sheet(isPresented: $options) {
            StudyOptionsSheet(coordinator: coordinator)
        }
        .sheet(isPresented: $edit) {
            ProfileEditorSheet(coordinator: coordinator, memberToEdit: coordinator.selectedMember)
        }
    }

    private func row(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(label)
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(StudyStyle.muted)
            }.frame(minHeight: 50).contentShape(Rectangle())
        }
    }
}

private struct StudyOptionsSheet: View {
    @ObservedObject var coordinator: AppCoordinator
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                SheetHeader(title: "Study options")
                VStack(spacing: 0) {
                    Toggle("Unmastered only", isOn: $coordinator.unmasteredOnly).frame(minHeight: 46)
                    Divider()
                    Toggle("Saved words only", isOn: $coordinator.savedOnly).frame(minHeight: 46)
                    Divider()
                    Toggle("Show all languages", isOn: $coordinator.showAllLanguages).frame(minHeight: 46)
                    Divider()
                    Toggle("Play word automatically", isOn: $coordinator.autoPlayAudio).frame(minHeight: 46)
                    Divider()
                    Toggle("Show Toisanese", isOn: $coordinator.toisanEnabled).frame(minHeight: 46)
                    Divider()
                    Toggle("Show phonetic guides", isOn: $coordinator.showPhonetics).frame(minHeight: 46)
                }
                .tint(StudyStyle.violet)
                .studyPanel()
                Button("Done") { dismiss() }.buttonStyle(StudyAction())
            }
            .studySheet()
        }
        .presentationDetents([.height(490), .large])
    }
}
