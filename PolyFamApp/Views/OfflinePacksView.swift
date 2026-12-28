import PolyFamCore
import SwiftData
import SwiftUI

public struct OfflinePacksView: View {
    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject private var packManager: PackDownloadManager
    @Query(sort: \Topic.sortOrder) private var localTopics: [Topic]
    @Query(sort: \Flashcard.englishText) private var localCards: [Flashcard]
    @State private var selected: PackItem?
    @State private var showAdvancedSource = false

    public init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
        _packManager = ObservedObject(wrappedValue: coordinator.packManager)
    }

    private var items: [PackItem] {
        let remote = packManager.availablePacks
        let local = localTopics.map { topic in
            PackItem(id: topic.id, title: topic.title, cards: localCards.filter { $0.topicId == topic.id },
                     remote: remote.first { $0.id == topic.id })
        }
        return local + remote.filter { pack in !local.contains { $0.id == pack.id } }.map {
            PackItem(id: $0.id, title: $0.title, cards: [], remote: $0)
        }
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Offline Packs").font(.title.bold()).tracking(-0.8)
                    Text("Keep your favorite topics ready for the road.")
                        .font(.subheadline).foregroundStyle(StudyStyle.muted)
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: "checkmark.circle").foregroundStyle(StudyStyle.mint)
                        Text("Built-in cards available offline").bold()
                    }
                    Text("\(SeedData.topics.count) topics · \(SeedData.cards.count) words")
                        .font(.footnote).foregroundStyle(StudyStyle.muted)
                }.studyPanel()
                HStack {
                    Text("HD image & audio packs").font(.headline)
                    Spacer()
                    Button {
                        refresh()
                    } label: {
                        if packManager.isRefreshingManifest {
                            ProgressView()
                        } else {
                            Image(systemName: "arrow.clockwise").frame(width: 44, height: 44)
                        }
                    }
                    .accessibilityLabel("Refresh remote catalog")
                    .disabled(packManager.isRefreshingManifest)
                }
                if let error = packManager.lastError {
                    Text(error).font(.footnote).foregroundStyle(StudyStyle.gold)
                }
                VStack(spacing: 0) {
                    ForEach(items) { item in
                        if item.id != items.first?.id { Divider() }
                        packRow(item)
                    }
                }.studyPanel()
                DisclosureGroup("Advanced Source", isExpanded: $showAdvancedSource) {
                    TextField("Custom manifest URL", text: $coordinator.manifestURLString, axis: .vertical)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.footnote).padding(12)
                        .background(StudyStyle.raised, in: RoundedRectangle(cornerRadius: 12))
                    Button("Refresh remote catalog", action: refresh)
                        .buttonStyle(StudyAction()).disabled(packManager.isRefreshingManifest)
                }.studyPanel()
                Button("Language & audio settings") { coordinator.showStudyOptions = true }
                    .buttonStyle(StudyAction(fill: StudyStyle.raised))
                SyncStatusPill(status: coordinator.authManager.syncStatus)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 16)
        }
        .sheet(item: $selected) { item in
            PackDetails(coordinator: coordinator, manager: packManager, item: item, refresh: refresh)
        }
    }

    private func refresh() {
        Task { await packManager.refreshManifest(from: coordinator.manifestURLString) }
    }

    private func packRow(_ item: PackItem) -> some View {
        let installed = packManager.isPackInstalledLocally(item.id)
        let downloading = packManager.activeDownloads.contains(item.id)
        let status = installed ? "Downloaded" : item.remote == nil ? "Built-in" : "HD available"
        return Button {
            selected = item
        } label: {
            HStack(spacing: 12) {
                Text(StudyStyle.symbol(for: item.id)).font(.title2)
                VStack(alignment: .leading, spacing: 5) {
                    Text(StudyStyle.title(item.title)).font(.subheadline.bold())
                    Text("\(item.count) cards · \(downloading ? "Downloading" : status)")
                        .font(.footnote).foregroundStyle(StudyStyle.muted)
                    if downloading {
                        ProgressView(value: packManager.downloadProgress[item.id] ?? 0)
                    }
                }
                Spacer()
                Image(systemName: installed ? "checkmark.circle" : item.remote == nil ? "chevron.right" : "arrow.down.to.line")
                    .foregroundStyle(installed ? StudyStyle.mint : StudyStyle.muted)
            }
            .padding(.vertical, 15)
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

private struct PackItem: Identifiable {
    let id: String
    let title: String
    let cards: [Flashcard]
    let remote: RemotePackDescriptor?
    var count: Int { cards.isEmpty ? remote?.cardCount ?? 0 : cards.count }
}

private struct PackDetails: View {
    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject var manager: PackDownloadManager
    let item: PackItem
    let refresh: () -> Void
    @Query private var cards: [Flashcard]
    @Environment(\.dismiss) private var dismiss
    @State private var error: String?

    init(coordinator: AppCoordinator, manager: PackDownloadManager, item: PackItem, refresh: @escaping () -> Void) {
        self.coordinator = coordinator
        self.manager = manager
        self.item = item
        self.refresh = refresh
        let topicID = item.id
        _cards = Query(filter: #Predicate<Flashcard> { $0.topicId == topicID })
    }

    var body: some View {
        let installed = manager.isPackInstalledLocally(item.id)
        let remote = manager.availablePacks.first { $0.id == item.id }
        let recorded = cards.filter { $0.toisanAudioFilename != nil }.count
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SheetHeader(title: StudyStyle.title(item.title))
                Text(installed ? "This HD pack is ready for offline practice." :
                    cards.isEmpty ? "Download this pack to study offline." : "Cards are available offline.")
                    .foregroundStyle(StudyStyle.muted)
                Text("\(cards.isEmpty ? item.count : cards.count) cards · \(recorded) recorded")
                    .font(.subheadline)
                if let message = error ?? manager.lastError {
                    Text(message).font(.footnote).foregroundStyle(StudyStyle.gold)
                }
                if manager.activeDownloads.contains(item.id) {
                    ProgressView(value: manager.downloadProgress[item.id] ?? 0)
                } else if installed {
                    Text(manager.installedPackSizeLabel(for: item.id)).font(.footnote)
                    Button("Remove HD pack", role: .destructive) {
                        do {
                            try manager.deleteLocalPack(topicId: item.id, repository: coordinator.repository)
                            dismiss()
                            coordinator.showNotice("HD pack removed")
                        } catch {
                            self.error = error.localizedDescription
                        }
                    }.buttonStyle(StudyAction())
                } else if let remote {
                    Button("Download HD pack · \(remote.formattedSize)") {
                        Task {
                            await manager.downloadAndInstall(pack: remote, repository: coordinator.repository)
                        }
                    }.buttonStyle(StudyAction())
                } else {
                    Button("Refresh remote catalog", action: refresh)
                        .buttonStyle(StudyAction()).disabled(manager.isRefreshingManifest)
                }
                if !cards.isEmpty {
                    Button("Study this topic") {
                        dismiss()
                        coordinator.openTopic(item.id)
                    }.buttonStyle(StudyAction(fill: StudyStyle.raised))
                }
            }.studySheet()
        }
        .presentationDetents([.medium, .large])
    }
}
