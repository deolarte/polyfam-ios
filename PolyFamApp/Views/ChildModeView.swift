import PolyFamCore
import SwiftData
import SwiftUI
import UIKit

public struct ChildModeView: View {
    @ObservedObject var coordinator: AppCoordinator
    let member: FamilyMember

    @Query(sort: \Flashcard.englishText) private var cards: [Flashcard]
    @Query private var progressEntries: [WordProgress]

    @State private var currentIndex: Int = 0
    @State private var starJarCount: Int = 0
    @State private var showStarCelebration: Bool = false
    @State private var showConfettiBurst: Bool = false
    @State private var showParentDashboard: Bool = false
    @State private var exitHoldProgress: Double = 0
    @State private var isHoldingExit: Bool = false
    @State private var holdTimer: Timer?

    private let starsPerJar = 5

    public init(coordinator: AppCoordinator, member: FamilyMember) {
        self.coordinator = coordinator
        self.member = member
    }

    private var wordsLearnedCount: Int {
        progressEntries.filter { $0.memberId == member.id && $0.isMastered }.count
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var wordSize = 39.0
    @State private var showExit = false
    @State private var topicID: String?
    @State private var challenge = 0
    @State private var answers = [Int]()
    @State private var retry = false

    private var deck: [Flashcard] {
        cards.filter { topicID == nil || $0.topicId == topicID }
    }

    private var currentCard: Flashcard? {
        deck.isEmpty ? nil : deck[currentIndex % deck.count]
    }

    public var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 18) {
                    HStack {
                        Button {
                            showParentDashboard = true
                        } label: {
                            HStack {
                                ProfileAvatar(member: member)
                                VStack(alignment: .leading) {
                                    Text("\(wordsLearnedCount) words learned").bold()
                                    Text("Topic milestones").font(.subheadline).foregroundStyle(StudyStyle.muted)
                                }
                            }
                        }.buttonStyle(.plain)
                        Spacer()
                        parentExitButton
                    }
                    VStack(spacing: 6) {
                        HStack(spacing: 7) {
                            ForEach(0..<starsPerJar, id: \.self) { index in
                                Image(systemName: index < starJarCount ? "star.fill" : "star")
                                    .font(.title)
                                    .foregroundStyle(StudyStyle.gold)
                            }
                        }.accessibilityHidden(true)
                        Text(starJarCount == starsPerJar ? "Amazing work!" : "\(starJarCount) of \(starsPerJar) stars")
                            .font(.footnote).foregroundStyle(StudyStyle.muted)
                    }
                    if let card = currentCard {
                        VStack(spacing: 10) {
                            Button {
                                playAndCelebrate(card)
                            } label: {
                                CardArtworkView(card: card, packManager: coordinator.packManager,
                                                size: min(270, max(175, geometry.size.height * 0.31)))
                            }
                            .accessibilityLabel("Play all languages for \(card.englishText)")
                            HStack {
                                Text(card.englishText).font(.system(size: wordSize, weight: .bold))
                                    .multilineTextAlignment(.center)
                                RoundButton(icon: "speaker.wave.2.fill", label: "Listen in English",
                                            fill: .clear, color: StudyStyle.lavender) {
                                    coordinator.audioService.speak(text: card.englishText, languageCode: "en-US")
                                }
                            }
                            TranslationRows(coordinator: coordinator, card: card)
                        }
                        .buttonStyle(.plain)
                        .studyCard()
                        .simultaneousGesture(DragGesture(minimumDistance: 40).onEnded { drag in
                            let delta = drag.translation
                            guard abs(delta.width) > 55, abs(delta.width) > abs(delta.height) else { return }
                            step(delta.width < 0 ? 1 : -1)
                        })
                        HStack {
                            Spacer()
                            RoundButton(icon: "chevron.left", label: "Previous", size: 59, fill: StudyStyle.violet) {
                                step(-1)
                            }
                            Spacer()
                            RoundButton(icon: "shuffle", label: "Shuffle", size: 59, fill: StudyStyle.gold,
                                        color: Color(hex: "#362415")) {
                                let count = deck.count
                                guard count > 0 else { return }
                                let offset = count > 1 ? Int.random(in: 1..<count) : 0
                                currentIndex = (currentIndex + offset) % count
                                if let card = currentCard { playAndCelebrate(card) }
                            }
                            Spacer()
                            RoundButton(icon: "chevron.right", label: "Next", size: 59, fill: StudyStyle.violet) {
                                step(1)
                            }
                            Spacer()
                        }
                    } else {
                        Text("Choose a topic with cards").studyPanel()
                    }
                }
                .padding(18)
                .frame(maxWidth: 500)
                .frame(maxWidth: .infinity)
            }
        }
        .onAppear { topicID = coordinator.childTopicID }
        .overlay {
            if showConfettiBurst && !reduceMotion {
                ConfettiBurstView().allowsHitTesting(false)
            }
            if showStarCelebration {
                Text(starJarCount == starsPerJar ? "🎉 Star jar full!" : "⭐ Great job!")
                    .font(.title2.bold()).padding(20)
                    .background(StudyStyle.raised, in: Capsule())
                    .allowsHitTesting(false)
            }
        }
        .sheet(isPresented: $showParentDashboard) {
            ParentMilestonesSheet(coordinator: coordinator, member: member) { id in
                topicID = id
                currentIndex = 0
                showParentDashboard = false
            }
        }
        .sheet(isPresented: $showExit) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    SheetHeader(title: "Return to Study?")
                    Text("For grown-ups · What is \(challenge) + 3?").foregroundStyle(StudyStyle.muted)
                    if retry { Text("Try again").foregroundStyle(StudyStyle.gold) }
                    HStack {
                        ForEach(answers, id: \.self) { answer in
                            Button("\(answer)") {
                                if answer == challenge + 3 {
                                    showExit = false
                                    exit()
                                } else {
                                    retry = true
                                    newChallenge()
                                }
                            }.buttonStyle(StudyAction(fill: StudyStyle.raised))
                        }
                    }
                }
                .studySheet()
            }
            .presentationDetents([.medium, .large])
        }
        .onDisappear { stopExitTimer() }
    }

    private func newChallenge() {
        challenge = Int.random(in: 2...8)
        answers = [challenge + 2, challenge + 3, challenge + 5].shuffled()
    }

    private func exit() {
        stopExitTimer()
        coordinator.audioService.stopAll()
        coordinator.isChildModeActive = false
        coordinator.studyTopicID = topicID
        coordinator.childTopicID = nil
        coordinator.selectedTab = .study
    }

    private var parentExitButton: some View {
        Button {
            newChallenge()
            retry = false
            showExit = true
        } label: {
            Image(systemName: "lock")
                .frame(width: 44, height: 44)
                .background(StudyStyle.surface, in: Circle())
                .overlay(Circle().trim(from: 0, to: exitHoldProgress)
                    .stroke(StudyStyle.lavender, lineWidth: 3).rotationEffect(.degrees(-90)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Exit child mode")
        .accessibilityHint("Tap for a math question or hold for three seconds")
        .onLongPressGesture(minimumDuration: 3, perform: exit) { pressing in
            if pressing { startExitTimer() } else { stopExitTimer() }
        }
    }

    private func step(_ delta: Int) {
        guard !deck.isEmpty else { return }
        currentIndex = (currentIndex % deck.count + delta + deck.count) % deck.count
        if let card = currentCard {
            coordinator.audioService.speak(text: card.englishText, languageCode: "en-US")
        }
        if delta == 1 { earnStar() }
    }

    private func startExitTimer() {
        isHoldingExit = true
        exitHoldProgress = 0
        holdTimer?.invalidate()
        holdTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { _ in
            Task { @MainActor in
                guard isHoldingExit else { return }
                exitHoldProgress = min(1.0, exitHoldProgress + (0.05 / 3.0))
            }
        }
    }

    private func stopExitTimer() {
        isHoldingExit = false
        holdTimer?.invalidate()
        holdTimer = nil
        exitHoldProgress = 0
    }

    private func playAndCelebrate(_ card: Flashcard) {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()

        coordinator.audioService.playAllLanguages(
            for: card,
            includeToisan: coordinator.toisanEnabled,
            packManager: coordinator.packManager
        )
        _ = try? coordinator.repository.recordPractice(member: member, card: card, markMastered: false)

        earnStar()
    }

    private func earnStar() {
        starJarCount = starJarCount % starsPerJar + 1
        if starJarCount == starsPerJar {
            showConfettiBurst = true
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { showConfettiBurst = false }
        }
        showStarCelebration = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) { showStarCelebration = false }
    }
}

struct ParentMilestonesSheet: View {
    @ObservedObject var coordinator: AppCoordinator
    let member: FamilyMember
    let select: (String) -> Void

    var body: some View {
        let breakdown = (try? coordinator.repository.masteredCountByTopic(for: member)) ?? []
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SheetHeader(title: "Topic Milestones")
                Text("\(member.name) · \(member.xpPoints) XP · \(member.currentStreak)d streak")
                Text("Daily goal · \(coordinator.repository.gamification.currentDailyXP(for: member)) / \(member.dailyXPGoal) XP")
                    .foregroundStyle(StudyStyle.muted)
                VStack(spacing: 0) {
                    ForEach(breakdown, id: \.topic.id) { item in
                        Button { select(item.topic.id) } label: {
                            HStack {
                                Text(StudyStyle.symbol(for: item.topic.id)).font(.title2)
                                VStack(alignment: .leading) {
                                    Text(StudyStyle.title(item.topic.title)).font(.subheadline.bold())
                                    StudyProgress(value: item.mastered, total: item.total)
                                }
                                Text("\(item.mastered)/\(item.total)").font(.footnote).foregroundStyle(StudyStyle.muted)
                            }
                            .padding(.vertical, 14)
                            .contentShape(Rectangle())
                        }
                        .disabled(item.total == 0)
                        Divider()
                    }
                }.buttonStyle(.plain).studyPanel()
            }.studySheet()
        }
    }
}

private struct ConfettiBurstView: View {
    @State private var animate = false
    private let emojis = ["🎉", "⭐️", "✨", "🌟", "🎈", "🏆"]

    var body: some View {
        ZStack {
            ForEach(0..<18, id: \.self) { idx in
                Text(emojis[idx % emojis.count])
                    .font(.title)
                    .offset(
                        x: animate ? CGFloat.random(in: -160...160) : 0,
                        y: animate ? CGFloat.random(in: -260...220) : 0
                    )
                    .opacity(animate ? 0 : 1)
                    .scaleEffect(animate ? 1.3 : 0.4)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.5)) {
                animate = true
            }
        }
    }
}
