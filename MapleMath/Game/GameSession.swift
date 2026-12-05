import Foundation
import Observation

/// Runs one game: practice (endless, no clock) or timed (fixed count, misses add time).
/// In both modes a wrong answer keeps you on the same question until you get it.
@MainActor @Observable
final class GameSession {
    enum Mode: String, Identifiable {
        case practice, timed
        var id: String { rawValue }
        var title: String { self == .practice ? "Practice" : "Timed challenge" }
    }

    enum Phase: Equatable {
        case countdown(Int)
        case playing
        case finished
    }

    enum Outcome { case correct, wrong, ignored }

    let mode: Mode
    let config: GameConfig
    let autoCheck: Bool

    private let generator: QuestionGenerator

    private(set) var phase: Phase
    private(set) var question: Question
    private(set) var typed = ""

    /// Questions answered correctly.
    private(set) var correctCount = 0
    /// Every wrong answer, across the whole game.
    private(set) var missCount = 0
    private(set) var missesThisQuestion = 0
    /// The wrong value most recently given, shown briefly as feedback.
    private(set) var lastWrongValue: Int?

    // Practice stats
    private(set) var firstTryCount = 0
    private(set) var streak = 0
    private(set) var bestStreak = 0
    /// Practice only: the answer is showing and the player taps Next.
    private(set) var isRevealed = false

    // Timed clock
    private(set) var startDate: Date?
    private(set) var endDate: Date?

    private var countdownTask: Task<Void, Never>?

    init(mode: Mode, config: GameConfig, autoCheck: Bool) {
        self.mode = mode
        self.config = config
        self.autoCheck = autoCheck
        generator = QuestionGenerator(config: config)
        question = generator.next(after: nil)
        phase = mode == .timed ? .countdown(3) : .playing
    }

    /// Starts the 3‑2‑1 countdown for timed games (no-op for practice).
    func begin() {
        guard mode == .timed, case .countdown = phase else { return }
        countdownTask?.cancel()
        countdownTask = Task { [weak self] in
            for n in stride(from: 3, through: 1, by: -1) {
                self?.phase = .countdown(n)
                try? await Task.sleep(for: .seconds(0.8))
                if Task.isCancelled { return }
            }
            guard let self else { return }
            self.phase = .playing
            self.startDate = Date()
        }
    }

    #if DEBUG
    /// Skips the countdown (unit tests).
    func forceStartForTesting() {
        phase = .playing
        startDate = Date()
    }
    #endif

    func stop() {
        countdownTask?.cancel()
        countdownTask = nil
    }

    // MARK: Clock

    var isPlaying: Bool { phase == .playing }
    var penaltyTotal: Double { Double(missCount) * config.penaltySeconds }

    func rawElapsed(at now: Date = Date()) -> Double {
        guard let startDate else { return 0 }
        return max(0, (endDate ?? now).timeIntervalSince(startDate))
    }

    func totalTime(at now: Date = Date()) -> Double { rawElapsed(at: now) + penaltyTotal }

    var progress: Double {
        mode == .timed ? Double(correctCount) / Double(max(config.questionCount, 1)) : 0
    }

    var acceptsInput: Bool { phase == .playing && !isRevealed }

    // MARK: Typing

    private var maxLength: Int { max(String(abs(question.answer)).count + 2, 4) }

    func appendDigit(_ digit: Int) {
        guard acceptsInput, (0...9).contains(digit) else { return }
        let digits = typed.filter(\.isNumber)
        guard digits.count < maxLength else { return }
        if digits == "0" { typed.removeLast() }   // no leading zeros
        typed.append(String(digit))
        if autoCheck, typed.filter(\.isNumber).count >= String(abs(question.answer)).count {
            submitTyped()
        }
    }

    func toggleSign() {
        guard acceptsInput, config.allowsNegativeAnswers else { return }
        if typed.hasPrefix("-") { typed.removeFirst() } else { typed.insert("-", at: typed.startIndex) }
    }

    func backspace() {
        guard acceptsInput, !typed.isEmpty else { return }
        typed.removeLast()
    }

    func clear() {
        guard acceptsInput else { return }
        typed = ""
    }

    @discardableResult
    func submitTyped() -> Outcome {
        guard let value = Int(typed) else { return .ignored }
        return submit(value)
    }

    /// Checks an answer from any source (keypad, keyboard, voice).
    @discardableResult
    func submit(_ value: Int) -> Outcome {
        guard acceptsInput else { return .ignored }
        if value == question.answer {
            handleCorrect()
            return .correct
        }
        handleWrong(value)
        return .wrong
    }

    // MARK: Practice helpers

    func revealAnswer() {
        guard mode == .practice, acceptsInput else { return }
        isRevealed = true
        typed = String(question.answer)
        streak = 0
    }

    func nextAfterReveal() {
        guard isRevealed else { return }
        isRevealed = false
        advance()
    }

    // MARK: Internals

    private func handleCorrect() {
        correctCount += 1
        if missesThisQuestion == 0 {
            firstTryCount += 1
            streak += 1
            bestStreak = max(bestStreak, streak)
        }
        if mode == .timed, correctCount >= config.questionCount {
            endDate = Date()
            typed = ""
            phase = .finished
            return
        }
        advance()
    }

    private func handleWrong(_ value: Int) {
        missCount += 1
        missesThisQuestion += 1
        lastWrongValue = value
        streak = 0
        typed = ""
    }

    private func advance() {
        question = generator.next(after: question)
        typed = ""
        missesThisQuestion = 0
        lastWrongValue = nil
    }

    // MARK: Results

    func makeEntry(playerName: String, date: Date = Date()) -> LeaderboardEntry? {
        guard mode == .timed, phase == .finished else { return nil }
        return LeaderboardEntry(
            date: date,
            playerName: playerName,
            totalTime: totalTime(),
            rawTime: rawElapsed(),
            misses: missCount,
            penaltySeconds: config.penaltySeconds,
            config: config
        )
    }
}

extension Double {
    /// "12.34s"
    var secondsLabel: String { String(format: "%.2fs", self) }
}
