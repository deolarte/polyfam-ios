import PolyFamCore
import SwiftUI
import UIKit

public struct AudioQuizView: View {
    @ObservedObject var coordinator: AppCoordinator
    let cards: [Flashcard]
    let onAnswerChange: (Bool) -> Void

    @State private var language: QuizLanguage?
    @State private var questions: [QuizQuestion] = []
    @State private var currentQuestionIndex: Int = 0
    @State private var selectedChoiceId: String? = nil
    @State private var isAnswerRevealed: Bool = false
    @State private var correctCount: Int = 0
    @State private var isQuizComplete: Bool = false
    @State private var earnedQuizXP: Int = 0

    public init(coordinator: AppCoordinator, cards: [Flashcard], onAnswerChange: @escaping (Bool) -> Void = { _ in }) {
        self.coordinator = coordinator
        self.cards = cards
        self.onAnswerChange = onAnswerChange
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
        .onDisappear { coordinator.audioService.stopAll() }
        .onChange(of: isAnswerRevealed) { _, answered in onAnswerChange(answered) }
        .onChange(of: coordinator.toisanEnabled) { _, _ in startNewQuiz() }
        .onChange(of: cards.map(\.id)) { _, _ in
            startNewQuiz()
        }
        .onChange(of: currentQuestion?.id, initial: true) { _, _ in
            if let question = currentQuestion, !isQuizComplete {
                playPromptAudio(for: question)
            }
        }
    }

    private func quizQuestionView(_ question: QuizQuestion) -> some View {
        VStack(spacing: 16) {
            VStack(spacing: 9) {
                HStack {
                    Text("Question \(currentQuestionIndex + 1) of \(questions.count)").font(.footnote.bold())
                    Spacer()
                    Label("\(correctCount) correct", systemImage: "checkmark").font(.footnote.bold())
                        .foregroundStyle(StudyStyle.mint)
                }
                StudyProgress(value: currentQuestionIndex + 1, total: questions.count)
            }
            VStack(spacing: 8) {
                Menu {
                    ForEach(QuizLanguage.allCases.filter { $0 != .toisan || coordinator.toisanEnabled }, id: \.self) { option in
                        Button(option.rawValue) {
                            language = option
                            playPromptAudio(for: question)
                        }
                    }
                } label: {
                    Label("Listen in \((language ?? question.language).rawValue)", systemImage: "chevron.down")
                        .font(.subheadline).foregroundStyle(StudyStyle.muted)
                        .frame(minHeight: 44)
                }
                Button {
                    playPromptAudio(for: question)
                } label: {
                    Label("Play word", systemImage: "speaker.wave.2.fill")
                }
                .buttonStyle(StudyAction())
                .frame(maxWidth: 190)
                if isAnswerRevealed {
                    Text(promptDisplayText(for: question)).font(.headline).foregroundStyle(StudyStyle.lavender)
                }
            }
            .frame(maxWidth: .infinity)
            .studyPanel()

            // 4 Choices Grid
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(question.choices) { choice in
                    choiceButton(choice, question: question)
                }
            }

            if isAnswerRevealed {
                HStack {
                    Text(selectedChoiceId == question.targetCard.id ? "Well done!" : "It’s \(question.targetCard.englishText)")
                        .font(.headline)
                    Spacer()
                    Button {
                        advanceQuestion()
                    } label: {
                        Label(currentQuestionIndex + 1 < questions.count ? "Next" : "Results", systemImage: "chevron.right")
                    }
                    .buttonStyle(StudyAction())
                    .frame(maxWidth: 140)
                }.id("feedback")
            }
        }
    }

    private func choiceButton(_ choice: Flashcard, question: QuizQuestion) -> some View {
        let isTarget = choice.id == question.targetCard.id
        let isSelected = choice.id == selectedChoiceId

        let borderColor: Color = {
            guard isAnswerRevealed else { return .clear }
            if isTarget { return StudyStyle.mint }
            if isSelected { return Color(hex: "#FF8C93") }
            return .clear
        }()

        return Button {
            handleChoiceTap(choice, question: question)
        } label: {
            VStack(spacing: 8) {
                CardArtworkView(card: choice, packManager: coordinator.packManager, size: 100)
                Text(choice.englishText)
                    .font(.subheadline.bold())
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .foregroundStyle(.primary)
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 18).fill(isAnswerRevealed && isTarget ? Color(hex: "#1D3A34") : StudyStyle.surface))
            .overlay(
                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(borderColor, lineWidth: 3)
            )
        }
        .buttonStyle(.plain)
        .disabled(isAnswerRevealed)
        .accessibilityValue(isAnswerRevealed && isTarget ? "Correct" : isAnswerRevealed && isSelected ? "Incorrect" : "")
    }

    private var quizSummaryView: some View {
        VStack(spacing: 20) {
            Image(systemName: "trophy.fill")
                .font(.system(size: 72))
                .foregroundStyle(.yellow)
                .shadow(color: .orange.opacity(0.4), radius: 12)

            Text("\(correctCount) out of \(questions.count)")
                .font(.largeTitle.bold())

            Text(correctCount == questions.count ? "Perfect round!" : "Nice practice. Keep going!")
                .font(.title3)
                .foregroundStyle(.secondary)

            Label("+\(earnedQuizXP) XP Earned", systemImage: "star.fill")
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(Capsule().fill(StudyStyle.raised))

            Button {
                startNewQuiz()
            } label: {
                Label("Play again", systemImage: "arrow.clockwise")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(StudyAction())
            .padding(.top, 8)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 24).fill(StudyStyle.surface))
    }

    // MARK: - Actions

    private func startNewQuiz() {
        coordinator.audioService.stopAll()
        language = nil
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
        switch language ?? question.language {
        case .english:
            coordinator.audioService.speak(text: card.englishText, languageCode: "en-US")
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
        switch language ?? question.language {
        case .english: return card.englishText
        case .mandarin:
            return coordinator.showPhonetics ? "\(card.mandarinCharacters) (\(card.mandarinPinyin))" : card.mandarinCharacters
        case .spanish:
            return card.spanishText
        case .toisan:
            let word = card.toisanCharacters ?? card.mandarinCharacters
            guard coordinator.showPhonetics, let phonetic = card.toisanPhonetic, !phonetic.isEmpty else { return word }
            return "\(word) (\(phonetic))"
        }
    }

    private func handleChoiceTap(_ choice: Flashcard, question: QuizQuestion) {
        guard !isAnswerRevealed else { return }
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
            coordinator.showNotice("Couldn’t save quiz progress")
        }
        isAnswerRevealed = false
        isQuizComplete = true
    }
}
