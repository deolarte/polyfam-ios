import PolyFamCore
import SwiftUI
import UIKit

public struct AudioQuizView: View {
    @ObservedObject var coordinator: AppCoordinator
    let cards: [Flashcard]

    @State private var questions: [QuizQuestion] = []
    @State private var currentQuestionIndex: Int = 0
    @State private var selectedChoiceId: String? = nil
    @State private var isAnswerRevealed: Bool = false
    @State private var correctCount: Int = 0
    @State private var isQuizComplete: Bool = false
    @State private var earnedQuizXP: Int = 0

    public init(coordinator: AppCoordinator, cards: [Flashcard]) {
        self.coordinator = coordinator
        self.cards = cards
    }

    private var currentQuestion: QuizQuestion? {
        guard currentQuestionIndex < questions.count else { return nil }
        return questions[currentQuestionIndex]
    }

    public var body: some View {
        VStack(spacing: 20) {
            if cards.count < 4 {
                ContentUnavailableView(
                    "Need More Words",
                    systemImage: "speaker.wave.2.circle",
                    description: Text("Select a topic with at least 4 flashcards to start an Audio Quiz.")
                )
            } else if isQuizComplete {
                quizSummaryView
            } else if let question = currentQuestion {
                quizQuestionView(question)
            } else {
                ProgressView("Preparing Quiz...")
                    .onAppear(perform: startNewQuiz)
            }
        }
        .padding(.horizontal)
        .onChange(of: cards.map(\.id)) { _, _ in
            startNewQuiz()
        }
    }

    private func quizQuestionView(_ question: QuizQuestion) -> some View {
        VStack(spacing: 18) {
            // Progress bar
            VStack(spacing: 6) {
                HStack {
                    Text("Question \(currentQuestionIndex + 1) of \(questions.count)")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Label("\(correctCount) correct", systemImage: "checkmark.circle.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.green)
                }
                ProgressView(value: Double(currentQuestionIndex + 1), total: Double(max(1, questions.count)))
                    .tint(.indigo)
            }

            // Audio prompt card
            VStack(spacing: 12) {
                Text("Listen in \(question.language.rawValue)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)

                Button {
                    playPromptAudio(for: question)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "speaker.wave.3.fill")
                            .font(.title2)
                        Text("Play Word")
                            .font(.headline)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 14)
                    .background(Capsule().fill(Color.indigo.gradient))
                    .shadow(color: .indigo.opacity(0.3), radius: 8, y: 4)
                }
                .buttonStyle(.plain)

                if isAnswerRevealed {
                    Text(promptDisplayText(for: question))
                        .font(.title3.bold())
                        .foregroundStyle(.indigo)
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(20)
            .background(RoundedRectangle(cornerRadius: 20).fill(Color(.secondarySystemBackground)))

            // 4 Choices Grid
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(question.choices) { choice in
                    choiceButton(choice, question: question)
                }
            }

            if isAnswerRevealed {
                Button {
                    advanceQuestion()
                } label: {
                    Text(currentQuestionIndex + 1 < questions.count ? "Next Question" : "Finish Quiz")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(.indigo)
            }
        }
        .onAppear {
            playPromptAudio(for: question)
        }
        .onChange(of: currentQuestionIndex) { _, _ in
            if let q = currentQuestion {
                playPromptAudio(for: q)
            }
        }
    }

    private func choiceButton(_ choice: Flashcard, question: QuizQuestion) -> some View {
        let isTarget = choice.id == question.targetCard.id
        let isSelected = choice.id == selectedChoiceId

        let borderColor: Color = {
            guard isAnswerRevealed else { return .clear }
            if isTarget { return .green }
            if isSelected { return .red }
            return .clear
        }()

        return Button {
            handleChoiceTap(choice, question: question)
        } label: {
            VStack(spacing: 8) {
                CardArtworkView(card: choice, packManager: coordinator.packManager, size: 100)
                Text(choice.englishText)
                    .font(.subheadline.bold())
                    .lineLimit(1)
                    .foregroundStyle(.primary)
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 18).fill(Color(.secondarySystemBackground)))
            .overlay(
                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(borderColor, lineWidth: 3)
            )
        }
        .buttonStyle(.plain)
        .disabled(isAnswerRevealed)
    }

    private var quizSummaryView: some View {
        VStack(spacing: 20) {
            Image(systemName: "trophy.fill")
                .font(.system(size: 72))
                .foregroundStyle(.yellow)
                .shadow(color: .orange.opacity(0.4), radius: 12)

            Text("Quiz Complete!")
                .font(.largeTitle.bold())

            Text("You got \(correctCount) out of \(questions.count) right")
                .font(.title3)
                .foregroundStyle(.secondary)

            Label("+\(earnedQuizXP) XP Earned", systemImage: "star.fill")
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(Capsule().fill(Color.indigo.gradient))

            Button {
                startNewQuiz()
            } label: {
                Label("Play Another 5-Word Quiz", systemImage: "arrow.clockwise")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(.indigo)
            .padding(.top, 8)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 24).fill(Color(.secondarySystemBackground)))
    }

    // MARK: - Actions

    private func startNewQuiz() {
        questions = GamificationEngine.generateQuiz(
            from: cards,
            count: 5,
            includeToisan: coordinator.toisanEnabled
        )
        currentQuestionIndex = 0
        selectedChoiceId = nil
        isAnswerRevealed = false
        correctCount = 0
        isQuizComplete = false
        earnedQuizXP = 0
    }

    private func playPromptAudio(for question: QuizQuestion) {
        let card = question.targetCard
        switch question.language {
        case .mandarin:
            coordinator.audioService.speak(text: card.mandarinCharacters, languageCode: "zh-CN")
        case .spanish:
            coordinator.audioService.speak(text: card.spanishText, languageCode: "es-MX")
        case .toisan:
            coordinator.audioService.playToisan(card: card, packManager: coordinator.packManager)
        }
    }

    private func promptDisplayText(for question: QuizQuestion) -> String {
        let card = question.targetCard
        switch question.language {
        case .mandarin:
            return "\(card.mandarinCharacters) (\(card.mandarinPinyin))"
        case .spanish:
            return card.spanishText
        case .toisan:
            return "\(card.toisanCharacters ?? card.mandarinCharacters) (\(card.toisanPhonetic ?? ""))"
        }
    }

    private func handleChoiceTap(_ choice: Flashcard, question: QuizQuestion) {
        selectedChoiceId = choice.id
        isAnswerRevealed = true

        let isCorrect = (choice.id == question.targetCard.id)
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(isCorrect ? .success : .error)

        if isCorrect {
            correctCount += 1
        }
    }

    private func advanceQuestion() {
        if currentQuestionIndex + 1 < questions.count {
            currentQuestionIndex += 1
            selectedChoiceId = nil
            isAnswerRevealed = false
        } else {
            finishQuiz()
        }
    }

    private func finishQuiz() {
        if let member = coordinator.selectedMember,
           let xp = try? coordinator.repository.gamification.awardXP(
               .completeQuiz(correctCount: correctCount, totalCount: questions.count),
               to: member
           ) {
            earnedQuizXP = xp
            coordinator.showXPToast(xp: xp, label: "Quiz Complete")
        } else {
            earnedQuizXP = XPAction.completeQuiz(correctCount: correctCount, totalCount: questions.count).xpAmount
        }
        isQuizComplete = true
    }
}
