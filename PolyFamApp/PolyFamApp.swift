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
    @State private var showProfilePicker: Bool = true

    var body: some View {
        ZStack(alignment: .top) {
            Group {
                if coordinator.isChildModeActive, let member = coordinator.selectedMember {
                    ChildModeView(coordinator: coordinator, member: member)
                } else if showProfilePicker || coordinator.selectedMember == nil {
                    ProfileSwitcherView(coordinator: coordinator) {
                        showProfilePicker = false
                    }
                } else {
                    MainTabView(coordinator: coordinator, onSwitchProfile: {
                        showProfilePicker = true
                    })
                }
            }

            if let toast = coordinator.activeXPToast {
                HStack(spacing: 8) {
                    Image(systemName: "star.fill")
                        .foregroundStyle(.yellow)
                    Text("+\(toast.xp) XP")
                        .font(.subheadline.bold())
                    Text("· \(toast.label)")
                        .font(.caption.weight(.medium))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    Capsule()
                        .fill(Color.indigo.gradient)
                        .shadow(color: .black.opacity(0.2), radius: 8, y: 4)
                )
                .padding(.top, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(100)
            }
        }
    }
}

private struct MainTabView: View {
    @ObservedObject var coordinator: AppCoordinator
    let onSwitchProfile: () -> Void
    @State private var selectedTab: AppCoordinator.AppTab = .study

    var body: some View {
        TabView(selection: $selectedTab) {
            FlashcardStudyView(coordinator: coordinator, onSwitchProfile: onSwitchProfile)
                .tabItem {
                    Label("Study", systemImage: "rectangle.stack.fill")
                }
                .tag(AppCoordinator.AppTab.study)

            LeaderboardView(coordinator: coordinator)
                .tabItem {
                    Label("Family", systemImage: "trophy.fill")
                }
                .tag(AppCoordinator.AppTab.family)

            OfflinePacksView(coordinator: coordinator)
                .tabItem {
                    Label("Packs", systemImage: "arrow.down.circle.fill")
                }
                .tag(AppCoordinator.AppTab.packs)
        }
        .onAppear { selectedTab = coordinator.selectedTab }
        .onChange(of: selectedTab) { _, newValue in coordinator.selectedTab = newValue }
        .onChange(of: coordinator.selectedTab) { _, newValue in selectedTab = newValue }
    }
}
