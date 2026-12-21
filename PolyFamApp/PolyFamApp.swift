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
    }
}

private struct MainTabView: View {
    @ObservedObject var coordinator: AppCoordinator
    let onSwitchProfile: () -> Void

    var body: some View {
        TabView {
            FlashcardStudyView(coordinator: coordinator, onSwitchProfile: onSwitchProfile)
                .tabItem {
                    Label("Study", systemImage: "rectangle.stack.fill")
                }

            LeaderboardView(coordinator: coordinator)
                .tabItem {
                    Label("Family", systemImage: "trophy.fill")
                }

            OfflinePacksView(coordinator: coordinator)
                .tabItem {
                    Label("Packs", systemImage: "arrow.down.circle.fill")
                }
        }
    }
}
