import AVFoundation
import Foundation
import PolyFamCore

@MainActor
public final class AudioService: NSObject, ObservableObject {
    @Published public private(set) var isPlayingSequence: Bool = false
    @Published public private(set) var isRecording: Bool = false
    @Published public private(set) var activeLanguageTag: String?
    @Published public private(set) var lastError: String?

    private let synthesizer = AVSpeechSynthesizer()
    private var audioPlayer: AVAudioPlayer?
    private var audioRecorder: AVAudioRecorder?
    private var sequenceTask: Task<Void, Never>?

    public override init() {
        super.init()
        synthesizer.delegate = self
    }

    public func configurePlaybackSession() {
        #if os(iOS)
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true)
        } catch {
            lastError = error.localizedDescription
        }
        #endif
    }

    public func stopAll() {
        sequenceTask?.cancel()
        sequenceTask = nil
        isPlayingSequence = false
        activeLanguageTag = nil
        synthesizer.stopSpeaking(at: .immediate)
        audioPlayer?.stop()
        audioPlayer = nil
    }

    public func speak(text: String, languageCode: String, localAudioURL: URL? = nil) {
        stopAll()
        configurePlaybackSession()

        if let url = localAudioURL, FileManager.default.fileExists(atPath: url.path) {
            playFile(at: url, tag: languageCode)
            return
        }

        activeLanguageTag = languageCode
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: languageCode)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.9
        synthesizer.speak(utterance)
    }

    public func playToisan(card: Flashcard, packManager: PackDownloadManager) {
        if let filename = card.toisanAudioFilename {
            let recordedURL = packManager.localRecordingURL(filename: filename)
            if FileManager.default.fileExists(atPath: recordedURL.path) {
                stopAll()
                configurePlaybackSession()
                playFile(at: recordedURL, tag: "toisan")
                return
            }
            if let packAudio = packManager.localMediaURL(topicId: card.topicId, assetName: "audio/\(filename)") {
                stopAll()
                configurePlaybackSession()
                playFile(at: packAudio, tag: "toisan")
                return
            }
        }

        // Offline fallback using Cantonese/Mandarin TTS if no custom .m4a is present
        let fallbackText = card.toisanCharacters ?? card.mandarinCharacters
        speak(text: fallbackText, languageCode: "zh-HK")
    }

    public func playAllLanguages(
        for card: Flashcard,
        includeToisan: Bool,
        packManager: PackDownloadManager,
        pauseSeconds: Double = 0.85
    ) {
        stopAll()
        configurePlaybackSession()
        isPlayingSequence = true

        sequenceTask = Task { [weak self] in
            guard let self else { return }
            let steps: [(tag: String, action: () -> Void)] = [
                ("en-US", { self.speakSingleUtterance(text: card.englishText, languageCode: "en-US") }),
                ("es-MX", { self.speakSingleUtterance(text: card.spanishText, languageCode: "es-MX") }),
                ("zh-CN", { self.speakSingleUtterance(text: card.mandarinCharacters, languageCode: "zh-CN") }),
            ]

            for step in steps {
                if Task.isCancelled { return }
                self.activeLanguageTag = step.tag
                step.action()
                try? await Task.sleep(nanoseconds: UInt64((1.4 + pauseSeconds) * 1_000_000_000))
            }

            if includeToisan, !Task.isCancelled {
                self.activeLanguageTag = "toisan"
                self.playToisanNonCancelling(card: card, packManager: packManager)
                try? await Task.sleep(nanoseconds: UInt64((1.4 + pauseSeconds) * 1_000_000_000))
            }

            if !Task.isCancelled {
                self.isPlayingSequence = false
                self.activeLanguageTag = nil
            }
        }
    }

    // MARK: - Toisan Recording (AVAudioRecorder)

    public func startToisanRecording(for card: Flashcard, packManager: PackDownloadManager) throws -> URL {
        stopAll()
        let filename = "\(card.id)-toisan.m4a"
        let destination = packManager.localRecordingURL(filename: filename)

        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        try session.setActive(true)
        #endif

        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44_100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
        ]

        let recorder = try AVAudioRecorder(url: destination, settings: settings)
        recorder.record()
        audioRecorder = recorder
        isRecording = true
        return destination
    }

    public func stopToisanRecording() -> URL? {
        guard let recorder = audioRecorder else { return nil }
        let url = recorder.url
        recorder.stop()
        audioRecorder = nil
        isRecording = false
        return url
    }

    // MARK: - Helpers

    private func speakSingleUtterance(text: String, languageCode: String) {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: languageCode)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.9
        synthesizer.speak(utterance)
    }

    private func playToisanNonCancelling(card: Flashcard, packManager: PackDownloadManager) {
        if let filename = card.toisanAudioFilename {
            let recordedURL = packManager.localRecordingURL(filename: filename)
            if FileManager.default.fileExists(atPath: recordedURL.path) {
                playFile(at: recordedURL, tag: "toisan")
                return
            }
        }
        speakSingleUtterance(text: card.toisanCharacters ?? card.mandarinCharacters, languageCode: "zh-HK")
    }

    private func playFile(at url: URL, tag: String) {
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            player.prepareToPlay()
            player.play()
            audioPlayer = player
            activeLanguageTag = tag
        } catch {
            lastError = error.localizedDescription
        }
    }
}

extension AudioService: AVSpeechSynthesizerDelegate {
    nonisolated public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            if self?.isPlayingSequence == false {
                self?.activeLanguageTag = nil
            }
        }
    }
}

extension AudioService: AVAudioPlayerDelegate {
    nonisolated public func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            if self?.isPlayingSequence == false {
                self?.activeLanguageTag = nil
            }
        }
    }
}
