import AVFoundation
import CarPlay
import MediaPlayer
import PolyFamCore
import SwiftData
import UIKit

@MainActor
public final class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    private var interfaceController: CPInterfaceController?
    private var modelContainer: ModelContainer?
    private var repository: PolyFamRepository?
    private let packManager = PackDownloadManager()
    private let synthesizer = AVSpeechSynthesizer()
    private var loopTask: Task<Void, Never>?

    public func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didConnect interfaceController: CPInterfaceController
    ) {
        self.interfaceController = interfaceController
        setupStorage()
        configureRemoteCommands()
        let rootTemplate = buildTopicsTemplate()
        interfaceController.setRootTemplate(rootTemplate, animated: true, completion: nil)
    }

    public func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didDisconnectInterfaceController interfaceController: CPInterfaceController
    ) {
        stopAudioLoop()
        self.interfaceController = nil
    }

    private func setupStorage() {
        do {
            let container = try PolyFamSchema.makeModelContainer(inMemory: false, cloudKitEnabled: false)
            self.modelContainer = container
            let repo = PolyFamRepository(context: container.mainContext)
            try repo.seedIfNeeded()
            self.repository = repo
        } catch {
            print("CarPlay storage setup failed: \(error.localizedDescription)")
        }
    }

    private func buildTopicsTemplate() -> CPListTemplate {
        var items: [CPListItem] = []

        let randomItem = CPListItem(
            text: "Random Mix",
            detailText: "Shuffle all downloaded words",
            image: UIImage(systemName: "shuffle")
        )
        randomItem.handler = { [weak self] _, completion in
            self?.startTopicLoop(topicId: nil, title: "Random Mix")
            completion()
        }
        items.append(randomItem)

        let topics = (try? repository?.fetchTopics(downloadedOnly: true)) ?? []
        for topic in topics {
            let item = CPListItem(
                text: topic.title,
                detailText: "Commute Audio Loop",
                image: UIImage(systemName: topic.iconName)
            )
            item.handler = { [weak self] _, completion in
                self?.startTopicLoop(topicId: topic.id, title: topic.title)
                completion()
            }
            items.append(item)
        }

        let section = CPListSection(items: items)
        return CPListTemplate(title: "Multilingual Commute", sections: [section])
    }

    private func startTopicLoop(topicId: String?, title: String) {
        stopAudioLoop()
        configurePlaybackAudioSession()

        let cards = (try? repository?.shuffledFlashcards(topicId: topicId)) ?? []
        guard !cards.isEmpty else { return }

        interfaceController?.pushTemplate(CPNowPlayingTemplate.shared, animated: true, completion: nil)

        loopTask = Task { [weak self] in
            guard let self else { return }
            var index = 0
            while !Task.isCancelled {
                let card = cards[index % cards.count]
                self.updateNowPlaying(card: card, topicTitle: title)

                // English -> pause -> Spanish -> pause -> Mandarin -> pause -> Toisan
                self.speak(card.englishText, languageCode: "en-US")
                try? await Task.sleep(nanoseconds: 2_200_000_000)
                if Task.isCancelled { break }

                self.speak(card.spanishText, languageCode: "es-MX")
                try? await Task.sleep(nanoseconds: 2_200_000_000)
                if Task.isCancelled { break }

                self.speak(card.mandarinCharacters, languageCode: "zh-CN")
                try? await Task.sleep(nanoseconds: 2_200_000_000)
                if Task.isCancelled { break }

                if let toisan = card.toisanCharacters, !toisan.isEmpty {
                    self.speak(toisan, languageCode: "zh-HK")
                    try? await Task.sleep(nanoseconds: 2_400_000_000)
                }

                index += 1
            }
        }
    }

    private func stopAudioLoop() {
        loopTask?.cancel()
        loopTask = nil
        synthesizer.stopSpeaking(at: .immediate)
    }

    private func configurePlaybackAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.allowBluetoothA2DP])
            try session.setActive(true)
        } catch {
            print("CarPlay audio session error: \(error.localizedDescription)")
        }
    }

    private func configureRemoteCommands() {
        let commandCenter = MPRemoteCommandCenter.shared()
        commandCenter.pauseCommand.addTarget { [weak self] _ in
            self?.stopAudioLoop()
            return .success
        }
        commandCenter.stopCommand.addTarget { [weak self] _ in
            self?.stopAudioLoop()
            return .success
        }
    }

    private func speak(_ text: String, languageCode: String) {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: languageCode)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.88
        synthesizer.speak(utterance)
    }

    private func updateNowPlaying(card: Flashcard, topicTitle: String) {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: "\(card.englishText) · \(card.spanishText)",
            MPMediaItemPropertyArtist: "\(card.mandarinCharacters) (\(card.mandarinPinyin))",
            MPMediaItemPropertyAlbumTitle: topicTitle,
            MPNowPlayingInfoPropertyPlaybackRate: 1.0,
        ]
        if let toisan = card.toisanPhonetic {
            info[MPMediaItemPropertyComposer] = "Toisan: \(toisan)"
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
