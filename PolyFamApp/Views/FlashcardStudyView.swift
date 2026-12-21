import PolyFamCore
import SwiftData
import SwiftUI
import UIKit

private enum StudyMode: String, CaseIterable {
    case flashcards = "Flashcards"
    case quiz = "Audio Quiz"
    case child = "Child Mode"
}

public struct FlashcardStudyView: View {
    @ObservedObject var coordinator: AppCoordinator
    let onSwitchProfile: () -> Void

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Query(sort: \Topic.sortOrder) private var topics: [Topic]
    @Query(sort: \Flashcard.englishText) private var allCards: [Flashcard]

    @State private var selectedMode: StudyMode = .flashcards
    @State private var selectedTopicId: String? = nil
    @State private var shuffledOrder: [String] = []
    @State private var currentIndex: Int = 0
    @State private var isFlipped: Bool = false
    @State private var showAllLanguages: Bool = false
    @State private var dragOffset: CGFloat = 0
    @State private var recordingCardId: String? = nil
    @State private var showProfileSettings: Bool = false
    @State private var showUnmasteredOnly: Bool = false

    public init(coordinator: AppCoordinator, onSwitchProfile: @escaping () -> Void) {
        self.coordinator = coordinator
        self.onSwitchProfile = onSwitchProfile
    }

    private var topicCards: [Flashcard] {
        allCards.filter { card in
            selectedTopicId == nil || card.topicId == selectedTopicId
        }
    }

    private var masteredTopicCount: Int {
        guard let member = coordinator.selectedMember else { return 0 }
        return topicCards.filter { coordinator.repository.isCardMastered(member: member, card: $0) }.count
    }

    private var filteredCards: [Flashcard] {
        let base: [Flashcard]
        if showUnmasteredOnly, let member = coordinator.selectedMember {
            base = topicCards.filter { !coordinator.repository.isCardMastered(member: member, card: $0) }
        } else {
            base = topicCards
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
        .sheet(isPresented: $showProfileSettings) {
            if let member = coordinator.selectedMember {
                ProfileEditorSheet(coordinator: coordinator, memberToEdit: member)
            }
        }
        .onAppear {
            if let topicID = coordinator.requestedStudyTopicID {
                selectTopic(topicID)
                coordinator.requestedStudyTopicID = nil
            }
        }
        .onChange(of: coordinator.requestedStudyTopicID) { _, topicID in
            guard let topicID else { return }
            selectTopic(topicID)
            coordinator.requestedStudyTopicID = nil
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
            VStack(spacing: 16) {
                Picker("Study Mode", selection: $selectedMode) {
                    ForEach(StudyMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .onChange(of: selectedMode) { _, newValue in
                    if newValue == .child {
                        coordinator.isChildModeActive = true
                        selectedMode = .flashcards
                    }
                }

                if horizontalSizeClass != .regular {
                    topicPickerStrip
                }

                if selectedMode == .quiz {
                    AudioQuizView(coordinator: coordinator, cards: filteredCards)
                } else {
                    flashcardsContent
                }
            }
            .padding(.top, 8)
        }
        .contentMargins(.bottom, 90, for: .scrollContent)
        .navigationTitle(coordinator.selectedMember?.name ?? "Study")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                HStack(spacing: 8) {
                    Button(action: onSwitchProfile) {
                        Text(coordinator.selectedMember?.avatarEmoji ?? "👤")
                            .font(.title3)
                    }
                    SyncStatusPill(status: coordinator.authManager.syncStatus)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showProfileSettings = true
                } label: {
                    Image(systemName: "gearshape.fill")
                }
            }
        }
    }

    @ViewBuilder
    private var flashcardsContent: some View {
        if !topicCards.isEmpty {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("\(masteredTopicCount) / \(topicCards.count) mastered")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(Int(Double(masteredTopicCount) / Double(max(1, topicCards.count)) * 100))%")
                            .font(.caption.bold().monospacedDigit())
                            .foregroundStyle(.green)
                    }
                    ProgressView(value: Double(masteredTopicCount), total: Double(max(1, topicCards.count)))
                        .tint(.green)
                }

                Toggle("Unmastered", isOn: $showUnmasteredOnly)
                    .toggleStyle(.button)
                    .buttonStyle(.bordered)
                    .tint(showUnmasteredOnly ? .indigo : .secondary)
                    .font(.caption.weight(.semibold))
                    .onChange(of: showUnmasteredOnly) { _, _ in
                        currentIndex = 0
                        isFlipped = false
                        shuffledOrder = []
                    }
            }
            .padding(.horizontal)
        }

        HStack(spacing: 12) {
            Button {
                shuffleCards()
            } label: {
                Label("Shuffle", systemImage: "shuffle")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.indigo)

            if let card = currentCard {
                Button {
                    playFullCard(card)
                } label: {
                    Label("Play All (+5 XP)", systemImage: "play.circle.fill")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(.horizontal)

        Picker("Card Language Display", selection: $showAllLanguages) {
            Text("Recall Flip").tag(false)
            Text("Show All Languages").tag(true)
        }
        .pickerStyle(.segmented)
        .padding(.horizontal)

        if let card = currentCard {
            let isMastered = coordinator.selectedMember.map {
                coordinator.repository.isCardMastered(member: $0, card: card)
            } ?? false

            FlippableFlashcardView(
                card: card,
                coordinator: coordinator,
                isFlipped: $isFlipped,
                showAllLanguages: showAllLanguages,
                isMastered: isMastered,
                isRecordingThisCard: recordingCardId == card.id,
                onSpeak: { text, code in
                    coordinator.audioService.speak(text: text, languageCode: code)
                },
                onPlayToisan: {
                    coordinator.audioService.playToisan(card: card, packManager: coordinator.packManager)
                },
                onToggleRecordToisan: {
                    toggleToisanRecording(for: card)
                },
                onMarkMastered: {
                    markMastered(card)
                }
            )
            .offset(x: dragOffset)
            .rotationEffect(.degrees(Double(dragOffset / 28)))
            .gesture(
                DragGesture()
                    .onChanged { value in
                        dragOffset = value.translation.width
                    }
                    .onEnded { value in
                        if value.translation.width < -75 {
                            goToNextCard()
                        } else if value.translation.width > 75 {
                            goToPreviousCard()
                        }
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                            dragOffset = 0
                        }
                    }
            )
            .padding(.horizontal)

            HStack(spacing: 24) {
                Button {
                    goToPreviousCard()
                } label: {
                    Label("Previous", systemImage: "chevron.left")
                }
                .disabled(currentIndex == 0)

                Text("\(min(currentIndex + 1, filteredCards.count)) / \(filteredCards.count)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)

                Button {
                    goToNextCard()
                } label: {
                    Label("Next", systemImage: "chevron.right")
                }
                .disabled(currentIndex >= filteredCards.count - 1)
            }
            .buttonStyle(.bordered)
            .padding(.bottom, 16)
        } else if showUnmasteredOnly && !topicCards.isEmpty {
            ContentUnavailableView {
                Label("All Words Mastered!", systemImage: "checkmark.seal.fill")
            } description: {
                Text("You've mastered every word in this topic. Switch off Unmastered to review them all.")
            } actions: {
                Button("Show All Cards") {
                    showUnmasteredOnly = false
                }
                .buttonStyle(.borderedProminent)
                .tint(.indigo)
            }
        } else {
            ContentUnavailableView(
                "No Flashcards",
                systemImage: "rectangle.stack",
                description: Text("Download a language pack or select another topic.")
            )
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
        isFlipped = false
    }

    private func shuffleCards() {
        let ids = allCards
            .filter { selectedTopicId == nil || $0.topicId == selectedTopicId }
            .map(\.id)
            .shuffled()
        shuffledOrder = ids
        currentIndex = 0
        isFlipped = false
    }

    private func goToNextCard() {
        guard currentIndex < filteredCards.count - 1 else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            currentIndex += 1
            isFlipped = false
        }
        autoPlayIfEnabled()
    }

    private func goToPreviousCard() {
        guard currentIndex > 0 else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            currentIndex -= 1
            isFlipped = false
        }
        autoPlayIfEnabled()
    }

    private func autoPlayIfEnabled() {
        guard coordinator.autoPlayAudio, let card = currentCard else { return }
        coordinator.audioService.playAllLanguages(
            for: card,
            includeToisan: coordinator.toisanEnabled,
            packManager: coordinator.packManager
        )
    }

    private func playFullCard(_ card: Flashcard) {
        coordinator.audioService.playAllLanguages(
            for: card,
            includeToisan: coordinator.toisanEnabled,
            packManager: coordinator.packManager
        )
        if let member = coordinator.selectedMember,
           let xp = try? coordinator.repository.recordPractice(member: member, card: card, markMastered: false) {
            coordinator.showXPToast(xp: xp, label: "Listened to Card")
        }
    }

    private func markMastered(_ card: Flashcard) {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
        if let member = coordinator.selectedMember,
           let xp = try? coordinator.repository.recordPractice(member: member, card: card, markMastered: true) {
            coordinator.showXPToast(xp: xp, label: "Word Mastered!")
        }
    }

    private func toggleToisanRecording(for card: Flashcard) {
        if recordingCardId == card.id {
            if let recordedURL = coordinator.audioService.stopToisanRecording() {
                try? coordinator.repository.updateToisanRecording(card: card, filename: recordedURL.lastPathComponent)
                if let member = coordinator.selectedMember,
                   let xp = try? coordinator.repository.gamification.awardXP(.recordToisanPronunciation, to: member) {
                    coordinator.showXPToast(xp: xp, label: "Toisan Recorded")
                }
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

private struct FlippableFlashcardView: View {
    let card: Flashcard
    @ObservedObject var coordinator: AppCoordinator
    @Binding var isFlipped: Bool
    let showAllLanguages: Bool
    let isMastered: Bool
    let isRecordingThisCard: Bool
    let onSpeak: (String, String) -> Void
    let onPlayToisan: () -> Void
    let onToggleRecordToisan: () -> Void
    let onMarkMastered: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                if showAllLanguages {
                    fullRevealBackView
                } else if !isFlipped {
                    recallFrontView
                        .transition(.opacity)
                } else {
                    fullRevealBackView
                        .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
                        .transition(.opacity)
                }
            }
            .rotation3DEffect(.degrees(showAllLanguages ? 0 : (isFlipped ? 180 : 0)), axis: (x: 0, y: 1, z: 0))
            .animation(.spring(response: 0.45, dampingFraction: 0.8), value: isFlipped)
            .onTapGesture {
                withAnimation {
                    isFlipped.toggle()
                }
            }

            HStack(spacing: 12) {
                Button {
                    withAnimation {
                        isFlipped.toggle()
                    }
                } label: {
                    Label(showAllLanguages ? "Recall Flip" : (isFlipped ? "Recall Mode" : "Reveal All 4 Languages"), systemImage: "arrow.triangle.2.circlepath")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button(action: onMarkMastered) {
                    Label(isMastered ? "Mastered" : "Got It (+15 XP)", systemImage: isMastered ? "checkmark.seal.fill" : "checkmark.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(isMastered ? .green : .teal)
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 24)
                .fill(Color(.secondarySystemBackground))
        )
    }

    private var recallFrontView: some View {
        VStack(spacing: 18) {
            CardArtworkView(card: card, packManager: coordinator.packManager, size: 220)

            VStack(spacing: 6) {
                Text(card.englishText)
                    .font(.largeTitle.bold())
                if coordinator.showPhonetics {
                    Text(card.englishPhonetic)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 12) {
                Button {
                    onSpeak(card.englishText, "en-US")
                } label: {
                    Label("Listen", systemImage: "speaker.wave.2.fill")
                        .font(.subheadline.bold())
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(hex: card.themeColorHex))

                Text("Tap card to flip")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 8)
    }

    private var fullRevealBackView: some View {
        VStack(spacing: 12) {
            CardArtworkView(card: card, packManager: coordinator.packManager, size: 130)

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
                            isRecordingThisCard ? "Stop & Save Toisan Recording" : "Record Toisan Audio (+25 XP)",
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
                if coordinator.showPhonetics {
                    Text(phonetic)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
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
