import PolyFamCore
import SwiftData
import SwiftUI

public struct ChildModeView: View {
    @ObservedObject var coordinator: AppCoordinator
    let member: FamilyMember

    @Query(sort: \Flashcard.englishText) private var cards: [Flashcard]
    @Query private var progressEntries: [WordProgress]

    @State private var currentIndex: Int = 0
    @State private var showStarCelebration: Bool = false
    @State private var exitHoldProgress: Double = 0
    @State private var isHoldingExit: Bool = false
    @State private var holdTimer: Timer?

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
                colors: [Color.yellow.opacity(0.22), Color.cyan.opacity(0.18)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 24) {
                // Parent milestone header & 3-second Parent Gate exit
                HStack {
                    HStack(spacing: 8) {
                        Text(member.avatarEmoji)
                            .font(.title2)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Words Learned: \(wordsLearnedCount)")
                                .font(.headline)
                            Text("Tap card to hear & earn stars!")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer()

                    parentExitButton
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                Spacer()

                if let card = currentCard {
                    Button {
                        playAndCelebrate(card)
                    } label: {
                        VStack(spacing: 18) {
                            Image(systemName: card.imageAssetName)
                                .resizable()
                                .scaledToFit()
                                .frame(height: 200)
                                .foregroundStyle(.indigo)
                                .padding(24)

                            Text(card.englishText)
                                .font(.system(size: 42, weight: .heavy, design: .rounded))
                                .foregroundStyle(.primary)

                            HStack(spacing: 18) {
                                Text(card.spanishText)
                                    .font(.title2.bold())
                                    .foregroundStyle(.orange)
                                Text("•")
                                    .foregroundStyle(.secondary)
                                Text("\(card.mandarinCharacters) (\(card.mandarinPinyin))")
                                    .font(.title2.bold())
                                    .foregroundStyle(.red)
                            }
                        }
                        .frame(maxWidth: 520)
                        .padding(28)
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

            if showStarCelebration {
                VStack {
                    Image(systemName: "star.fill")
                        .font(.system(size: 96))
                        .foregroundStyle(.yellow)
                        .shadow(color: .orange, radius: 12)
                    Text("Great Job!")
                        .font(.title.bold())
                        .foregroundStyle(.orange)
                }
                .transition(.scale.combined(with: .opacity))
            }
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
        coordinator.audioService.playAllLanguages(
            for: card,
            includeToisan: coordinator.toisanEnabled,
            packManager: coordinator.packManager
        )
        try? coordinator.repository.recordPractice(member: member, card: card, markMastered: false)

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
