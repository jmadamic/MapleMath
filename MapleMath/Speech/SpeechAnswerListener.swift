import AVFoundation
import Foundation
import Observation
import Speech

/// Listens to the microphone during a game and hands spoken numbers to the game.
///
/// A fresh recognition task starts for each question so the transcript only ever
/// holds the current answer. A number that matches the answer is accepted at once;
/// any other number has to sit unchanged for `settleDelay` before it counts, because
/// partial results pass through wrong values on the way ("forty" before "forty two").
@MainActor @Observable
final class SpeechAnswerListener {
    enum State: Equatable {
        case off
        case starting
        case listening
        case denied
        case unavailable(String)
    }

    private(set) var state: State = .off
    /// What the recogniser heard for the current question, shown on screen.
    private(set) var heard = ""

    var settleDelay: Double = 1.0

    /// Return true if the value is the right answer.
    private var isCorrect: (Int) -> Bool = { _ in false }
    /// Numbers the player may say while reading the question aloud; never counted as misses.
    private var ignoredValues: Set<Int> = []
    private var onAnswer: (Int) -> Void = { _ in }

    private let recognizer = SFSpeechRecognizer(locale: Locale.current) ?? SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private let audioEngine = AVAudioEngine()
    private let requestBox = RequestBox()
    private var task: SFSpeechRecognitionTask?
    private var generation = 0
    private var settleTask: Task<Void, Never>?
    private var submittedThisTask = false

    func configure(onAnswer: @escaping (Int) -> Void) {
        self.onAnswer = onAnswer
    }

    /// Asks for permission (first time only) and starts the microphone.
    func start() async {
        guard state == .off else { return }
        state = .starting

        let speechStatus = await withCheckedContinuation { cont in
            SFSpeechRecognizer.requestAuthorization { cont.resume(returning: $0) }
        }
        guard speechStatus == .authorized else { state = .denied; return }
        guard await AVAudioApplication.requestRecordPermission() else { state = .denied; return }
        guard let recognizer, recognizer.isAvailable else {
            state = .unavailable("Speech recognition isn't available right now.")
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .duckOthers])
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let input = audioEngine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0 else {
                state = .unavailable("No microphone found.")
                return
            }
            let box = requestBox
            input.removeTap(onBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                box.append(buffer)
            }
            audioEngine.prepare()
            try audioEngine.start()
            state = .listening
            restartRecognition()
        } catch {
            state = .unavailable("Couldn't start the microphone.")
        }
    }

    func stop() {
        settleTask?.cancel()
        generation += 1
        task?.cancel()
        task = nil
        requestBox.replace(with: nil)
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        if state == .listening || state == .starting { state = .off }
        heard = ""
    }

    /// Point the listener at a new question; clears what was heard.
    func listen(for question: Question) {
        let answer = question.answer
        isCorrect = { $0 == answer }
        ignoredValues = [question.a, question.b].filter { $0 != answer }.reduce(into: []) { $0.insert($1) }
        restartRecognition()
    }

    /// Stop counting speech (e.g. countdown, results) without releasing the mic.
    func pause() {
        isCorrect = { _ in false }
        ignoredValues = []
        settleTask?.cancel()
        onPause = true
    }

    private var onPause = false

    private func restartRecognition() {
        settleTask?.cancel()
        heard = ""
        submittedThisTask = false
        onPause = false
        guard state == .listening, let recognizer else { return }

        generation += 1
        let myGeneration = generation
        task?.cancel()

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.taskHint = .search
        request.addsPunctuation = false
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }
        request.contextualStrings = (0...20).map(String.init)
        requestBox.replace(with: request)

        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let failed = error != nil
            Task { @MainActor [weak self] in
                guard let self, self.generation == myGeneration else { return }
                if let text { self.handle(text: text, isFinal: isFinal) }
                // Tasks end on silence timeouts or errors; keep listening.
                if (failed || isFinal), self.state == .listening {
                    self.restartRecognition()
                }
            }
        }
    }

    private func handle(text: String, isFinal: Bool) {
        heard = text
        guard !onPause, !submittedThisTask, let value = SpokenNumberParser.lastNumber(in: text) else { return }
        settleTask?.cancel()

        if isCorrect(value) {
            commit(value)
            return
        }
        if ignoredValues.contains(value) { return }
        if isFinal {
            commit(value)
            return
        }
        let delay = settleDelay
        let gen = generation
        settleTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled, let self, self.generation == gen else { return }
            self.commit(value)
        }
    }

    private func commit(_ value: Int) {
        submittedThisTask = true
        onAnswer(value)
        // Start over so the next attempt isn't mixed with this one.
        restartRecognition()
    }
}

/// Lets the audio thread append buffers to whichever request is current.
private final class RequestBox: @unchecked Sendable {
    private let lock = NSLock()
    private var request: SFSpeechAudioBufferRecognitionRequest?

    func replace(with new: SFSpeechAudioBufferRecognitionRequest?) {
        lock.lock()
        request?.endAudio()
        request = new
        lock.unlock()
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        lock.lock()
        request?.append(buffer)
        lock.unlock()
    }
}
