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

    private var currentCard: Flashcard? {
        guard !cards.isEmpty else { return nil }
        return cards[currentIndex % cards.count]
    }

    public var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.yellow.opacity(0.22), Color.cyan.opacity(0.18), Color.pink.opacity(0.12)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 18) {
                // Header: Star Jar + Parent Dashboard + 3s Parent Gate
                HStack(spacing: 12) {
                    Button {
                        showParentDashboard = true
                    } label: {
                        HStack(spacing: 8) {
                            Text(member.avatarEmoji)
                                .font(.title2)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Words Learned: \(wordsLearnedCount)")
                                    .font(.headline)
                                Text("Tap for Topic Milestones")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(.ultraThinMaterial))
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    parentExitButton
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                // Star Jar Progress Bar (5 stars = celebration!)
                HStack(spacing: 10) {
                    ForEach(0..<starsPerJar, id: \.self) { index in
                        Image(systemName: index < starJarCount ? "star.fill" : "star")
                            .font(.title2)
                            .foregroundStyle(index < starJarCount ? .yellow : .secondary.opacity(0.4))
                            .scaleEffect(index < starJarCount ? 1.1 : 1.0)
                            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: starJarCount)
                    }
                    Text("\(starJarCount)/\(starsPerJar)")
                        .font(.subheadline.bold().monospacedDigit())
                        .foregroundStyle(.orange)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .background(Capsule().fill(.regularMaterial))

                Spacer()

                if let card = currentCard {
                    Button {
                        playAndCelebrate(card)
                    } label: {
                        VStack(spacing: 16) {
                            CardArtworkView(card: card, packManager: coordinator.packManager, size: 220)

                            Text(card.englishText)
                                .font(.system(size: 40, weight: .heavy, design: .rounded))
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.center)

                            VStack(spacing: 6) {
                                Text(card.spanishText)
                                    .font(.title2.bold())
                                    .foregroundStyle(.orange)
                                Text("\(card.mandarinCharacters) · \(card.mandarinPinyin)")
                                    .font(.title2.bold())
                                    .foregroundStyle(.red)
                                if coordinator.toisanEnabled, let toisan = card.toisanCharacters {
                                    Text("台山: \(toisan) (\(card.toisanPhonetic ?? ""))")
                                        .font(.headline)
                                        .foregroundStyle(.purple)
                                }
                            }
                        }
                        .frame(maxWidth: 540)
                        .padding(24)
                        .background(
                            RoundedRectangle(cornerRadius: 32)
                                .fill(.regularMaterial)
                                .shadow(color: .black.opacity(0.08), radius: 16, y: 8)
                        )
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 20)
                }

                Spacer()

                HStack(spacing: 28) {
                    Button {
                        currentIndex = (currentIndex - 1 + max(cards.count, 1)) % max(cards.count, 1)
                    } label: {
                        Image(systemName: "arrow.left.circle.fill")
                            .font(.system(size: 54))
                    }

                    Button {
                        currentIndex = Int.random(in: 0..<max(cards.count, 1))
                        if let card = currentCard {
                            playAndCelebrate(card)
                        }
                    } label: {
                        Image(systemName: "shuffle.circle.fill")
                            .font(.system(size: 62))
                            .foregroundStyle(.orange)
                    }

                    Button {
                        currentIndex = (currentIndex + 1) % max(cards.count, 1)
                    } label: {
                        Image(systemName: "arrow.right.circle.fill")
                            .font(.system(size: 54))
                    }
                }
                .padding(.bottom, 28)
            }

            if showConfettiBurst {
                ConfettiBurstView()
                    .allowsHitTesting(false)
            }

            if showStarCelebration {
                VStack(spacing: 8) {
                    Image(systemName: starJarCount == 0 ? "party.popper.fill" : "star.fill")
                        .font(.system(size: 92))
                        .foregroundStyle(.yellow)
                        .shadow(color: .orange, radius: 12)
                    Text(starJarCount == 0 ? "Star Jar Full! +XP" : "Great Job!")
                        .font(.title.bold())
                        .foregroundStyle(.orange)
                }
                .padding(24)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28))
                .transition(.scale.combined(with: .opacity))
            }
        }
        .sheet(isPresented: $showParentDashboard) {
            ParentMilestonesSheet(coordinator: coordinator, member: member)
        }
    }

    private var parentExitButton: some View {
        VStack(spacing: 4) {
            ZStack {
                Circle()
                    .stroke(Color.secondary.opacity(0.3), lineWidth: 4)
                    .frame(width: 44, height: 44)
                Circle()
                    .trim(from: 0, to: exitHoldProgress)
                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 44, height: 44)
                Image(systemName: "lock.open.fill")
                    .font(.body)
            }
            Text("Hold 3s")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
        .onLongPressGesture(minimumDuration: 3.0, maximumDistance: 40) {
            stopExitTimer()
            coordinator.audioService.stopAll()
            coordinator.isChildModeActive = false
        } onPressingChanged: { pressing in
            if pressing {
                startExitTimer()
            } else {
                stopExitTimer()
            }
        }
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

        starJarCount += 1
        let jarCompleted = starJarCount >= starsPerJar
        if jarCompleted {
            starJarCount = 0
            showConfettiBurst = true
            let notif = UINotificationFeedbackGenerator()
            notif.notificationOccurred(.success)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                showConfettiBurst = false
            }
        }

        withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) {
            showStarCelebration = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
            withAnimation {
                showStarCelebration = false
            }
        }
    }
}

private struct ParentMilestonesSheet: View {
    @ObservedObject var coordinator: AppCoordinator
    let member: FamilyMember
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let breakdown = (try? coordinator.repository.masteredCountByTopic(for: member)) ?? []
        NavigationStack {
            List {
                Section("Summary") {
                    LabeledContent("Total XP", value: "\(member.xpPoints) XP")
                    LabeledContent("Current Streak", value: "\(member.currentStreak) days")
                    LabeledContent("Daily Goal", value: "\(coordinator.repository.gamification.currentDailyXP(for: member)) / \(member.dailyXPGoal) XP")
                }

                Section("Words Learned by Topic") {
                    ForEach(breakdown, id: \.topic.id) { item in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Label(item.topic.title, systemImage: item.topic.iconName)
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                Text("\(item.mastered) / \(item.total)")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            ProgressView(value: Double(item.mastered), total: Double(max(1, item.total)))
                                .tint(Color(hex: item.topic.themeColorHex))
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
            .navigationTitle("\(member.name)'s Milestones")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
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
