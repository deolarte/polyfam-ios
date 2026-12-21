import PolyFamCore
import SwiftData
import SwiftUI

public struct OfflinePacksView: View {
    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject private var packManager: PackDownloadManager
    @Query(sort: \Topic.sortOrder) private var localTopics: [Topic]
    @Query(sort: \Flashcard.englishText) private var localCards: [Flashcard]
    @State private var showAdvancedSource = false

    public init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
        self._packManager = ObservedObject(wrappedValue: coordinator.packManager)
    }

    public var body: some View {
        NavigationStack {
            List {
                Section("Language & Sync Preferences") {
                    Toggle("Enable Toisan (Taishanese)", isOn: $coordinator.toisanEnabled)
                    Toggle("Show IPA & Phonetics", isOn: $coordinator.showPhonetics)
                    Toggle("Auto-Play Audio on New Card", isOn: $coordinator.autoPlayAudio)
                    HStack {
                        Text("iCloud Sync Status")
                        Spacer()
                        SyncStatusPill(status: coordinator.authManager.syncStatus)
                    }
                }

                Section("Manifest Source") {
                    Text(coordinator.manifestURLString)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)

                    Button {
                        Task {
                            await packManager.refreshManifest(from: coordinator.manifestURLString)
                        }
                    } label: {
                        HStack {
                            Label("Refresh Remote Catalog", systemImage: "arrow.clockwise")
                            if packManager.isRefreshingManifest {
                                Spacer()
                                ProgressView()
                            }
                        }
                    }

                    if let error = packManager.lastError {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }

                    DisclosureGroup("Advanced Source", isExpanded: $showAdvancedSource) {
                        TextField("Custom manifest URL", text: $coordinator.manifestURLString)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                }

                Section("Available Remote Packs") {
                    if packManager.availablePacks.isEmpty {
                        Text("Tap 'Refresh Remote Catalog' to load downloadable HD image & audio packs. Built-in seed cards remain available offline.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(packManager.availablePacks) { pack in
                            RemotePackRow(
                                pack: pack,
                                isInstalled: packManager.isPackInstalledLocally(pack.id),
                                progress: packManager.downloadProgress[pack.id],
                                isDownloading: packManager.activeDownloads.contains(pack.id),
                                onDownload: {
                                    Task {
                                        await packManager.downloadAndInstall(pack: pack, repository: coordinator.repository)
                                    }
                                },
                                onDelete: {
                                    try? packManager.deleteLocalPack(topicId: pack.id, repository: coordinator.repository)
                                }
                            )
                        }
                    }
                }

                Section("Installed Offline Topics") {
                    ForEach(localTopics.filter(\.isDownloadedOffline)) { topic in
                        let cards = localCards.filter { $0.topicId == topic.id }
                        let recorded = cards.filter { $0.toisanAudioFilename != nil }.count
                        Button {
                            coordinator.openTopic(topic.id)
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Label(topic.title, systemImage: topic.iconName)
                                        .font(.headline)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption.bold())
                                        .foregroundStyle(.secondary)
                                }
                                HStack(spacing: 12) {
                                    Text("\(cards.count) cards")
                                    Text("\(recorded)/\(cards.count) recorded")
                                    Text(packManager.installedPackSizeLabel(for: topic.id))
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .navigationTitle("Offline Packs")
            .contentMargins(.bottom, 90, for: .scrollContent)
        }
    }
}

private struct RemotePackRow: View {
    let pack: RemotePackDescriptor
    let isInstalled: Bool
    let progress: Double?
    let isDownloading: Bool
    let onDownload: () -> Void
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(pack.title, systemImage: pack.iconName)
                    .font(.headline)
                Spacer()
                Text("\(pack.cardCount) cards · \(pack.formattedSize)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let progress, isDownloading {
                ProgressView(value: progress)
            } else {
                HStack {
                    if isInstalled {
                        Label("Downloaded", systemImage: "checkmark.circle.fill")
                            .font(.caption.bold())
                            .foregroundStyle(.green)
                        Spacer()
                        Button("Delete Local Pack", role: .destructive, action: onDelete)
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                    } else {
                        Button("Download Pack", action: onDownload)
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}
