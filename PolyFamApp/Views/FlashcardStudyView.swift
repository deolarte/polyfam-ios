import PolyFamCore
import SwiftData
import SwiftUI
import UIKit

private enum StudyMode: String, CaseIterable {
    case flashcards = "Flashcards"
    case quiz = "Audio Quiz"
    case child = "Child Mode"
}

struct FlashcardStudyView: View {
    @ObservedObject var coordinator: AppCoordinator
    @Query(sort: \Topic.sortOrder) private var topics: [Topic]
    @Query(sort: \Flashcard.englishText) private var allCards: [Flashcard]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .largeTitle) private var wordSize = 36.0
    @State private var mode = StudyMode.flashcards
    @State private var topicID: String?
    @State private var shuffledOrder: [String] = []
    @State private var index = 0
    @State private var revealed = false
    @State private var recordingCardId: String?
    @Environment(\.scenePhase) private var scenePhase

    private var topicCards: [Flashcard] {
        allCards.filter { topicID == nil || $0.topicId == topicID }
    }

    private var mastered: Set<String> {
        Set((coordinator.selectedMember?.progressEntries ?? []).filter(\.isMastered).map(\.cardId))
    }

    private var saved: Set<String> {
        Set((coordinator.selectedMember?.progressEntries ?? []).filter(\.isBookmarked).map(\.cardId))
    }

    private var deck: [Flashcard] {
        let masteredIDs = mastered
        let savedIDs = saved
        let cards = topicCards.filter {
            (!coordinator.unmasteredOnly || !masteredIDs.contains($0.id)) &&
            (!coordinator.savedOnly || savedIDs.contains($0.id))
        }
        guard !shuffledOrder.isEmpty else { return cards }
        let positions = Dictionary(uniqueKeysWithValues: shuffledOrder.enumerated().map { ($1, $0) })
        return cards.sorted { positions[$0.id, default: .max] < positions[$1.id, default: .max] }
    }

    private var current: Flashcard? {
        let cards = deck
        return cards.isEmpty ? nil : cards[min(index, cards.count - 1)]
    }

    var body: some View {
        GeometryReader { geometry in
            ScrollViewReader { proxy in
                ScrollView {
                    let compact = geometry.size.height < 570
                    VStack(spacing: compact ? 9 : 14) {
                        modes
                        topicsStrip
                        if mode == .quiz {
                            AudioQuizView(coordinator: coordinator, cards: topicCards) { answered in
                                scroll(proxy, to: answered ? "feedback" : "study", anchor: answered ? .bottom : .top)
                            }
                        } else {
                            progress
                            if let card = current {
                                flashcard(card, height: compact ? 175 : min(250, geometry.size.height * 0.37))
                                pager
                            } else {
                                emptyDeck
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, compact ? 4 : 12)
                    .id("study")
                }
                .onChange(of: revealed) { _, value in
                    if value { scroll(proxy, to: "actions", anchor: .bottom) }
                }
                .onChange(of: current?.id) { _, _ in
                    revealed = false
                    scroll(proxy, to: "study", anchor: .top)
                }
                .onChange(of: coordinator.showAllLanguages) { _, show in
                    if show { scroll(proxy, to: "actions", anchor: .bottom) }
                }
                .onChange(of: mode) { _, _ in scroll(proxy, to: "study", anchor: .top) }
            }
        }
        .onAppear {
            topicID = coordinator.studyTopicID
            openRequestedTopic()
        }
        .onChange(of: topicID) { _, id in coordinator.studyTopicID = id }
        .onChange(of: coordinator.requestedStudyTopicID) { _, _ in openRequestedTopic() }
        .onChange(of: coordinator.unmasteredOnly) { _, _ in resetDeck() }
        .onChange(of: coordinator.savedOnly) { _, _ in resetDeck() }
        .onChange(of: coordinator.showAllLanguages) { _, _ in revealed = false }
        .onChange(of: deck.count) { _, count in
            index = min(index, max(0, count - 1))
        }
        .onDisappear {
            stopRecording()
            coordinator.audioService.stopAll()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { stopRecording() }
        }
    }

    private func stopRecording() {
        if let id = recordingCardId, let card = allCards.first(where: { $0.id == id }) {
            toggleToisanRecording(for: card)
        }
    }

    private func scroll(_ proxy: ScrollViewProxy, to id: String, anchor: UnitPoint) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            proxy.scrollTo(id, anchor: anchor)
        }
    }

    private func layout(spacing: CGFloat) -> AnyLayout {
        if typeSize.isAccessibilitySize { return AnyLayout(VStackLayout(spacing: spacing)) }
        return AnyLayout(HStackLayout(spacing: spacing))
    }

    private var modes: some View {
        let modesLayout = layout(spacing: 2)
        return modesLayout {
            ForEach(StudyMode.allCases, id: \.self) { option in
                Button {
                    if option == .child {
                        coordinator.resetFilters()
                        coordinator.childTopicID = topicID
                        coordinator.isChildModeActive = true
                    } else if mode != option {
                        mode = option
                        resetDeck()
                    }
                } label: {
                    Text(option.rawValue)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(mode == option ? Color.white : StudyStyle.muted)
                        .frame(maxWidth: .infinity, minHeight: 37)
                        .background(mode == option ? StudyStyle.violet : .clear, in: RoundedRectangle(cornerRadius: 12))
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityAddTraits(mode == option ? .isSelected : [])
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 4)
        .background(StudyStyle.surface, in: RoundedRectangle(cornerRadius: 16))
        .disabled(recordingCardId != nil)
    }

    private var topicsStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    chip("All", id: nil).id("all")
                    ForEach(topics) { topic in
                        chip(StudyStyle.title(topic.title), id: topic.id).id(topic.id)
                    }
                }
                .padding(.horizontal, 18)
            }
            .onChange(of: topicID, initial: true) { _, id in
                scroll(proxy, to: id ?? "all", anchor: .center)
            }
        }
        .padding(.horizontal, -18)
        .disabled(recordingCardId != nil)
    }

    private func chip(_ title: String, id: String?) -> some View {
        let selected = topicID == id
        return Button {
            topicID = id
            resetDeck()
        } label: {
            HStack(spacing: 6) {
                if let id {
                    Text(StudyStyle.symbol(for: id))
                } else {
                    Image(systemName: "square.grid.2x2.fill")
                }
                Text(title)
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(selected ? StudyStyle.lavender : Color(hex: "#D9D7E4"))
            .padding(.horizontal, 13).padding(.vertical, 9)
            .background(selected ? Color(hex: "#302D4C") : Color(hex: "#20202A"), in: Capsule())
            .overlay(Capsule().stroke(selected ? StudyStyle.violet : StudyStyle.border))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var progress: some View {
        let ids = mastered
        let count = topicCards.filter { ids.contains($0.id) }.count
        return VStack(spacing: 0) {
            HStack {
                Image(systemName: "checkmark.circle").foregroundStyle(StudyStyle.mint)
                Text("\(count) of \(topicCards.count) mastered").font(.footnote.bold())
                Spacer()
                Button {
                    coordinator.showStudyOptions = true
                } label: {
                    Label(coordinator.savedOnly && coordinator.unmasteredOnly ? "Saved · Unmastered" :
                            coordinator.savedOnly ? "Saved" : coordinator.unmasteredOnly ? "Unmastered" : "Study options",
                          systemImage: "slider.horizontal.3")
                        .font(.caption).foregroundStyle(StudyStyle.muted)
                        .frame(minHeight: 44)
                }
                .disabled(recordingCardId != nil)
            }
            StudyProgress(value: count, total: topicCards.count)
        }
        .padding(.top, -9)
    }

    private func flashcard(_ card: Flashcard, height: CGFloat) -> some View {
        let bookmarked = saved.contains(card.id)
        let learned = mastered.contains(card.id)
        let expanded = revealed || coordinator.showAllLanguages
        return VStack(spacing: 0) {
            Button { flip(card) } label: {
                CardArtworkView(card: card, packManager: coordinator.packManager, size: height)
            }
            .accessibilityLabel(coordinator.showAllLanguages ? "Play all languages" :
                                revealed ? "Hide translations" : "Reveal translations")
            .overlay(alignment: .topTrailing) {
                RoundButton(icon: bookmarked ? "bookmark.fill" : "bookmark",
                            label: bookmarked ? "Remove from saved" : "Save word",
                            size: 36, fill: .white.opacity(0.65), color: Color(hex: "#663E43")) {
                    bookmark(card, saved: !bookmarked)
                }.padding(9).disabled(recordingCardId != nil)
            }
            Button { flip(card) } label: {
                Text(card.englishText)
                    .font(.system(size: wordSize, weight: .bold))
                    .tracking(-1).multilineTextAlignment(.center)
                    .padding(.top, 15)
            }
            if coordinator.showPhonetics {
                ViewThatFits(in: .horizontal) {
                    HStack {
                        Text(card.englishPhonetic).foregroundStyle(StudyStyle.muted)
                        Divider().frame(height: 14)
                        listenButton(card)
                    }
                    VStack(spacing: 0) {
                        Text(card.englishPhonetic).foregroundStyle(StudyStyle.muted)
                        listenButton(card)
                    }
                }
                .disabled(recordingCardId != nil)
            } else {
                listenButton(card).disabled(recordingCardId != nil)
            }
            if expanded {
                TranslationRows(coordinator: coordinator, card: card)
                    .disabled(recordingCardId != nil)
                if !coordinator.showAllLanguages || coordinator.toisanEnabled {
                    audioControls(card)
                }
            }
            let actionsLayout = layout(spacing: 9)
            actionsLayout {
                Button {
                    flip(card)
                } label: {
                    Label(coordinator.showAllLanguages ? "Play all" : revealed ? "Hide" : "Reveal",
                          systemImage: coordinator.showAllLanguages ? "speaker.wave.2" : "arrow.triangle.2.circlepath")
                }
                .buttonStyle(StudyAction(fill: StudyStyle.raised))
                Button {
                    if !learned && !markMastered(card) { return }
                    if !coordinator.unmasteredOnly || learned { step(1) }
                    revealed = false
                } label: {
                    Label(learned ? "Mastered" : "Got it!", systemImage: "checkmark.circle")
                }
                .buttonStyle(StudyAction(fill: learned ? StudyStyle.mint : StudyStyle.violet,
                                         color: learned ? Color(hex: "#102F28") : .white))
            }
            .padding(3)
            .disabled(recordingCardId != nil)
            .id("actions")
        }
        .buttonStyle(.plain)
        .studyCard()
        .simultaneousGesture(DragGesture(minimumDistance: 40).onEnded { drag in
            let delta = drag.translation
            guard recordingCardId == nil, abs(delta.width) > 55, abs(delta.width) > abs(delta.height) else { return }
            step(delta.width < 0 ? 1 : -1)
        })
    }

    private func audioControls(_ card: Flashcard) -> some View {
        let audioLayout = layout(spacing: 8)
        return audioLayout {
            if !coordinator.showAllLanguages {
                Button { playFullCard(card) } label: {
                    Label("Play all", systemImage: "speaker.wave.2").frame(minHeight: 44)
                }.disabled(recordingCardId != nil)
            }
            if coordinator.toisanEnabled {
                if !coordinator.showAllLanguages && !typeSize.isAccessibilitySize { Spacer() }
                Button { toggleToisanRecording(for: card) } label: {
                    Label(recordingCardId == nil ? "Record Toisan" : "Stop & save",
                          systemImage: recordingCardId == nil ? "mic" : "stop.fill")
                        .frame(minHeight: 44)
                }
                .foregroundStyle(recordingCardId == nil ? StudyStyle.lavender : Color.red)
            }
        }
        .font(.subheadline.weight(.semibold))
        .frame(minHeight: 46)
        .padding(.horizontal, 7)
        .padding(.bottom, 6)
    }

    private func listenButton(_ card: Flashcard) -> some View {
        Button {
            coordinator.audioService.speak(text: card.englishText, languageCode: "en-US")
        } label: {
            Label("Listen", systemImage: "speaker.wave.2.fill")
                .font(.subheadline.weight(.semibold)).foregroundStyle(StudyStyle.lavender)
                .frame(minHeight: 44)
        }
    }

    private var pager: some View {
        HStack {
            RoundButton(icon: "chevron.left", label: "Previous card") { step(-1) }
            Spacer()
            (Text("\(min(index + 1, deck.count))") + Text(" / \(deck.count)").foregroundColor(StudyStyle.muted))
                .font(.subheadline.weight(.semibold))
            Spacer()
            Button {
                let old = current?.id
                shuffledOrder = topicCards.map(\.id).shuffled()
                index = deck.first?.id == old && deck.count > 1 ? 1 : 0
                revealed = false
                coordinator.showNotice("Cards shuffled")
            } label: {
                Label("Shuffle", systemImage: "shuffle")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(StudyStyle.muted).frame(minHeight: 44)
            }
            Spacer()
            RoundButton(icon: "chevron.right", label: "Next card") { step(1) }
        }
        .buttonStyle(.plain)
        .disabled(recordingCardId != nil)
    }

    private var emptyDeck: some View {
        VStack(spacing: 12) {
            Text(coordinator.savedOnly ? "🔖" : "🎉").font(.largeTitle)
            Text(coordinator.savedOnly ? "No saved words here" : topicCards.isEmpty ? "No cards in this topic" : "All caught up!")
                .font(.title3.bold())
            Text(coordinator.savedOnly ? "Tap the bookmark on a card to save it." :
                    topicCards.isEmpty ? "Choose another topic to study." : "You’ve mastered every word in this set.")
                .font(.subheadline).foregroundStyle(StudyStyle.muted)
            Button("Show all words") {
                coordinator.resetFilters()
                if topicCards.isEmpty { topicID = nil }
            }.buttonStyle(StudyAction())
        }.studyPanel()
    }

    private func openRequestedTopic() {
        guard let id = coordinator.requestedStudyTopicID else { return }
        topicID = id
        mode = .flashcards
        resetDeck()
        coordinator.requestedStudyTopicID = nil
    }

    private func resetDeck() {
        index = 0
        revealed = false
        shuffledOrder = []
    }

    private func flip(_ card: Flashcard) {
        guard recordingCardId == nil else { return }
        if coordinator.showAllLanguages {
            playFullCard(card)
        } else {
            revealed.toggle()
        }
    }

    private func step(_ delta: Int) {
        let count = deck.count
        guard count > 0 else { return }
        index = (min(index, count - 1) + delta + count) % count
        revealed = false
        if coordinator.autoPlayAudio, let card = current {
            coordinator.audioService.speak(text: card.englishText, languageCode: "en-US")
        }
    }

    private func bookmark(_ card: Flashcard, saved: Bool) {
        guard let member = coordinator.selectedMember else { return }
        do {
            try coordinator.repository.setBookmarked(saved, member: member, card: card)
            coordinator.showNotice(saved ? "Word saved" : "Removed from saved")
        } catch {
            coordinator.showNotice(error.localizedDescription)
        }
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

    private func markMastered(_ card: Flashcard) -> Bool {
        guard let member = coordinator.selectedMember else { return false }
        do {
            let xp = try coordinator.repository.recordPractice(member: member, card: card, markMastered: true)
            if xp > 0 {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                coordinator.showXPToast(xp: xp, label: "Great work!")
            }
            return true
        } catch {
            coordinator.showNotice(error.localizedDescription)
            return false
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
                coordinator.showNotice(error.localizedDescription)
            }
        }
    }
}
