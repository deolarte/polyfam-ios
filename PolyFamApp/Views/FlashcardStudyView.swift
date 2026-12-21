import PolyFamCore
import SwiftData
import SwiftUI
import UIKit

public struct FlashcardStudyView: View {
    @ObservedObject var coordinator: AppCoordinator
    let onSwitchProfile: () -> Void

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Query(sort: \Topic.sortOrder) private var topics: [Topic]
    @Query(sort: \Flashcard.englishText) private var allCards: [Flashcard]

    @State private var selectedTopicId: String? = nil
    @State private var shuffledOrder: [String] = []
    @State private var currentIndex: Int = 0
    @State private var recordingCardId: String? = nil

    public init(coordinator: AppCoordinator, onSwitchProfile: @escaping () -> Void) {
        self.coordinator = coordinator
        self.onSwitchProfile = onSwitchProfile
    }

    private var filteredCards: [Flashcard] {
        let base = allCards.filter { card in
            selectedTopicId == nil || card.topicId == selectedTopicId
        }
        if shuffledOrder.isEmpty {
            return base
        }
        let byId = Dictionary(uniqueKeysWithValues: base.map { ($0.id, $0) })
        let ordered = shuffledOrder.compactMap { byId[$0] }
        return ordered.isEmpty ? base : ordered
    }

    private var currentCard: Flashcard? {
        let list = filteredCards
        guard !list.isEmpty else { return nil }
        return list[min(currentIndex, list.count - 1)]
    }

    public var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                NavigationSplitView {
                    topicSidebar
                } detail: {
                    studyDetail
                }
            } else {
                NavigationStack {
                    studyDetail
                }
            }
        }
    }

    private var topicSidebar: some View {
        List(selection: $selectedTopicId) {
            Button {
                selectTopic(nil)
            } label: {
                Label("All Topics", systemImage: "square.grid.2x2.fill")
            }
            .tag(String?.none)

            ForEach(topics) { topic in
                Button {
                    selectTopic(topic.id)
                } label: {
                    Label(topic.title, systemImage: topic.iconName)
                }
                .tag(Optional(topic.id))
            }
        }
        .navigationTitle("Topics")
    }

    private var studyDetail: some View {
        ScrollView {
            VStack(spacing: 18) {
                if horizontalSizeClass != .regular {
                    topicPickerStrip
                }

                HStack(spacing: 12) {
                    Button {
                        shuffleCards()
                    } label: {
                        Label("Random Shuffle", systemImage: "shuffle")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.indigo)

                    if let card = currentCard {
                        Button {
                            coordinator.audioService.playAllLanguages(
                                for: card,
                                includeToisan: coordinator.toisanEnabled,
                                packManager: coordinator.packManager
                            )
                            markPracticed(card)
                        } label: {
                            Label("Play All", systemImage: "play.circle.fill")
                                .font(.headline)
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .padding(.horizontal)

                if let card = currentCard {
                    FlashcardCardView(
                        card: card,
                        coordinator: coordinator,
                        isRecordingThisCard: recordingCardId == card.id,
                        onSpeak: { text, code in
                            coordinator.audioService.speak(text: text, languageCode: code)
                            markPracticed(card)
                        },
                        onPlayToisan: {
                            coordinator.audioService.playToisan(card: card, packManager: coordinator.packManager)
                            markPracticed(card)
                        },
                        onToggleRecordToisan: {
                            toggleToisanRecording(for: card)
                        }
                    )
                    .padding(.horizontal)

                    HStack(spacing: 24) {
                        Button {
                            withAnimation {
                                currentIndex = max(0, currentIndex - 1)
                            }
                        } label: {
                            Label("Previous", systemImage: "chevron.left")
                        }
                        .disabled(currentIndex == 0)

                        Text("\(min(currentIndex + 1, filteredCards.count)) / \(filteredCards.count)")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)

                        Button {
                            withAnimation {
                                currentIndex = min(filteredCards.count - 1, currentIndex + 1)
                            }
                        } label: {
                            Label("Next", systemImage: "chevron.right")
                        }
                        .disabled(currentIndex >= filteredCards.count - 1)
                    }
                    .buttonStyle(.bordered)
                    .padding(.bottom, 16)
                } else {
                    ContentUnavailableView("No Flashcards", systemImage: "rectangle.stack", description: Text("Download a language pack or select another topic."))
                }
            }
            .padding(.top, 8)
        }
        .navigationTitle(coordinator.selectedMember?.name ?? "Study")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(action: onSwitchProfile) {
                    Text(coordinator.selectedMember?.avatarEmoji ?? "👤")
                        .font(.title3)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    coordinator.isChildModeActive = true
                } label: {
                    Label("Child Mode", systemImage: "face.smiling.fill")
                }
            }
        }
    }

    private var topicPickerStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                topicChip(title: "All", icon: "square.grid.2x2.fill", id: nil)
                ForEach(topics) { topic in
                    topicChip(title: topic.title, icon: topic.iconName, id: topic.id)
                }
            }
            .padding(.horizontal)
        }
    }

    private func topicChip(title: String, icon: String, id: String?) -> some View {
        let isSelected = selectedTopicId == id
        return Button {
            selectTopic(id)
        } label: {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Capsule().fill(isSelected ? Color.accentColor : Color(.secondarySystemBackground)))
                .foregroundStyle(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    private func selectTopic(_ id: String?) {
        selectedTopicId = id
        shuffledOrder = []
        currentIndex = 0
    }

    private func shuffleCards() {
        let ids = allCards
            .filter { selectedTopicId == nil || $0.topicId == selectedTopicId }
            .map(\.id)
            .shuffled()
        shuffledOrder = ids
        currentIndex = 0
    }

    private func markPracticed(_ card: Flashcard) {
        guard let member = coordinator.selectedMember else { return }
        try? coordinator.repository.recordPractice(member: member, card: card)
    }

    private func toggleToisanRecording(for card: Flashcard) {
        if recordingCardId == card.id {
            if let recordedURL = coordinator.audioService.stopToisanRecording() {
                try? coordinator.repository.updateToisanRecording(card: card, filename: recordedURL.lastPathComponent)
                Task {
                    await coordinator.cloudKitAssets.uploadRecording(cardId: card.id, fileURL: recordedURL)
                }
            }
            recordingCardId = nil
        } else {
            do {
                _ = try coordinator.audioService.startToisanRecording(for: card, packManager: coordinator.packManager)
                recordingCardId = card.id
            } catch {
                recordingCardId = nil
            }
        }
    }
}

private struct FlashcardCardView: View {
    let card: Flashcard
    @ObservedObject var coordinator: AppCoordinator
    let isRecordingThisCard: Bool
    let onSpeak: (String, String) -> Void
    let onPlayToisan: () -> Void
    let onToggleRecordToisan: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            cardVisual
                .frame(height: 180)
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 20).fill(Color(.tertiarySystemBackground)))

            languageRow(
                badge: "EN",
                tint: .blue,
                primary: card.englishText,
                phonetic: card.englishPhonetic,
                onSpeak: { onSpeak(card.englishText, "en-US") }
            )

            languageRow(
                badge: "ES",
                tint: .orange,
                primary: card.spanishText,
                phonetic: card.spanishPhonetic,
                onSpeak: { onSpeak(card.spanishText, "es-MX") }
            )

            languageRow(
                badge: "中文",
                tint: .red,
                primary: card.mandarinCharacters,
                phonetic: card.mandarinPinyin,
                onSpeak: { onSpeak(card.mandarinCharacters, "zh-CN") }
            )

            if coordinator.toisanEnabled {
                VStack(spacing: 8) {
                    languageRow(
                        badge: "台山",
                        tint: .purple,
                        primary: card.toisanCharacters ?? card.mandarinCharacters,
                        phonetic: card.toisanPhonetic ?? "Custom / Family Dialect",
                        onSpeak: onPlayToisan
                    )

                    Button(action: onToggleRecordToisan) {
                        Label(
                            isRecordingThisCard ? "Stop & Save Toisan Recording" : "Record Toisan Audio",
                            systemImage: isRecordingThisCard ? "stop.circle.fill" : "mic.circle.fill"
                        )
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(isRecordingThisCard ? .red : .purple)
                }
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 24)
                .fill(Color(.secondarySystemBackground))
        )
    }

    @ViewBuilder
    private var cardVisual: some View {
        if let imageURL = coordinator.packManager.localMediaURL(topicId: card.topicId, assetName: "images/\(card.imageAssetName)"),
           let uiImage = UIImage(contentsOfFile: imageURL.path) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFit()
                .padding(12)
        } else {
            Image(systemName: card.imageAssetName)
                .resizable()
                .scaledToFit()
                .foregroundStyle(.tint)
                .padding(32)
        }
    }

    private func languageRow(
        badge: String,
        tint: Color,
        primary: String,
        phonetic: String,
        onSpeak: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 12) {
            Text(badge)
                .font(.caption.bold())
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Capsule().fill(tint))

            VStack(alignment: .leading, spacing: 2) {
                Text(primary)
                    .font(.title3.bold())
                Text(phonetic)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button(action: onSpeak) {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.title3)
                    .padding(10)
                    .background(Circle().fill(tint.opacity(0.15)))
                    .foregroundStyle(tint)
            }
            .buttonStyle(.plain)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(.systemBackground)))
    }
}
