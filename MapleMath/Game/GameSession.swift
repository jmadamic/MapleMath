import Foundation
import Observation

/// A question answered wrongly in a one-try mode, kept for the results screen.
struct MissedQuestion: Identifiable, Hashable {
    let id = UUID()
    let question: Question
    let given: Int
}

/// Runs one game.
/// - practice: endless, no clock; a wrong answer keeps you on the question.
/// - timed: fixed count against the clock; a wrong answer keeps you on the question and adds time.
/// - quiz: fixed count, no clock, one try each; a wrong answer shows the right one.
/// - madMinute: 60 seconds, one try each; a wrong answer moves straight on.
@MainActor @Observable
final class GameSession {
    enum Mode: String, Identifiable, CaseIterable {
        case practice, timed, quiz, madMinute
        var id: String { rawValue }

        var title: String {
            switch self {
            case .practice: "Practice"
            case .timed: "Timed challenge"
            case .quiz: "Quiz"
            case .madMinute: "Mad minute"
            }
        }

        /// One answer per question, right or wrong, then move on.
        var isOneTry: Bool { self == .quiz || self == .madMinute }
        /// Starts with 3‑2‑1 because a clock is running.
        var hasCountdown: Bool { self == .timed || self == .madMinute }

        var runKind: RunKind? {
            switch self {
            case .practice: nil
            case .timed: .timed
            case .quiz: .quiz
            case .madMinute: .madMinute
            }
        }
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
    /// How many of those were spoken.
    private(set) var voiceCorrectCount = 0
    /// Every wrong answer, across the whole game.
    private(set) var missCount = 0
    private(set) var missesThisQuestion = 0
    /// The wrong value most recently given, shown briefly as feedback.
    private(set) var lastWrongValue: Int?
    /// Questions finished, right or wrong (quiz and mad minute).
    private(set) var answeredCount = 0
    /// One-try modes: every question got wrong, in order.
    private(set) var missed: [MissedQuestion] = []

    // Practice stats
    private(set) var firstTryCount = 0
    private(set) var streak = 0
    private(set) var bestStreak = 0
    /// Practice (after "Show me") and quiz (after a wrong answer): the answer is
    /// showing and the player taps Next.
    private(set) var isRevealed = false

    // Timed clock
    private(set) var startDate: Date?
    private(set) var endDate: Date?

    private var countdownTask: Task<Void, Never>?
    private var minuteTask: Task<Void, Never>?

    init(mode: Mode, config: GameConfig, autoCheck: Bool) {
        self.mode = mode
        self.config = config
        self.autoCheck = autoCheck
        generator = QuestionGenerator(config: config)
        question = generator.next(after: nil)
        phase = mode.hasCountdown ? .countdown(3) : .playing
        // Quizzes aren't timed, but the time taken is kept with the score.
        if mode == .quiz { startDate = Date() }
    }

    /// Starts the 3‑2‑1 countdown for clocked games (no-op otherwise).
    func begin() {
        guard mode.hasCountdown, case .countdown = phase else { return }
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
            self.startMinuteIfNeeded()
        }
    }

    private func startMinuteIfNeeded() {
        guard mode == .madMinute else { return }
        minuteTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(GameConfig.madMinuteSeconds))
            if Task.isCancelled { return }
            self?.timeUp()
        }
    }

    /// Mad minute: the 60 seconds are over.
    func timeUp() {
        guard mode == .madMinute, phase == .playing, let startDate else { return }
        endDate = startDate.addingTimeInterval(GameConfig.madMinuteSeconds)
        finish()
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
        minuteTask?.cancel()
        minuteTask = nil
    }

    // MARK: Clock

    var isPlaying: Bool { phase == .playing }
    var penaltyTotal: Double { Double(missCount) * config.penaltySeconds }

    func rawElapsed(at now: Date = Date()) -> Double {
        guard let startDate else { return 0 }
        return max(0, (endDate ?? now).timeIntervalSince(startDate))
    }

    func totalTime(at now: Date = Date()) -> Double { rawElapsed(at: now) + penaltyTotal }

    /// Mad minute: seconds left on the clock.
    func remaining(at now: Date = Date()) -> Double {
        max(0, GameConfig.madMinuteSeconds - rawElapsed(at: now))
    }

    var progress: Double {
        let total = Double(max(config.questionCount, 1))
        switch mode {
        case .timed: return Double(correctCount) / total
        case .quiz: return Double(answeredCount) / total
        case .practice, .madMinute: return 0
        }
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
    func submit(_ value: Int, byVoice: Bool = false) -> Outcome {
        guard acceptsInput else { return .ignored }
        if value == question.answer {
            if byVoice { voiceCorrectCount += 1 }
            handleCorrect()
            return .correct
        }
        if mode.isOneTry { handleOneTryWrong(value) } else { handleWrong(value) }
        return .wrong
    }

    // MARK: Practice helpers

    func revealAnswer() {
        guard mode == .practice, acceptsInput else { return }
        isRevealed = true
        typed = String(question.answer)
        streak = 0
        lastAnswerCorrect = false
    }

    func nextAfterReveal() {
        guard isRevealed, phase == .playing else { return }
        isRevealed = false
        if mode == .quiz, answeredCount >= config.questionCount {
            finish()
        } else {
            advance()
        }
    }

    // MARK: Internals

    private func handleCorrect() {
        lastAnswerCorrect = true
        correctCount += 1
        if mode.isOneTry { answeredCount += 1 }
        if missesThisQuestion == 0 {
            firstTryCount += 1
            streak += 1
            bestStreak = max(bestStreak, streak)
        }
        let done = switch mode {
        case .timed: correctCount >= config.questionCount
        case .quiz: answeredCount >= config.questionCount
        case .practice, .madMinute: false
        }
        if done {
            finish()
            return
        }
        advance()
        lastMissed = nil
    }

    /// Whether the most recent answer was right (for "Correct. Next: …" announcements).
    private(set) var lastAnswerCorrect = false

    /// Mad minute: the last question got wrong, shown with its answer until the next one is answered.
    private(set) var lastMissed: MissedQuestion?

    /// Quiz shows the right answer and waits for Next; mad minute moves straight on.
    private func handleOneTryWrong(_ value: Int) {
        lastAnswerCorrect = false
        missCount += 1
        answeredCount += 1
        streak = 0
        let miss = MissedQuestion(question: question, given: value)
        missed.append(miss)
        if mode == .quiz {
            lastWrongValue = value
            isRevealed = true
            typed = ""
        } else {
            advance()
            lastMissed = miss
        }
    }

    private func finish() {
        if endDate == nil { endDate = Date() }
        typed = ""
        stop()
        phase = .finished
    }

    private func handleWrong(_ value: Int) {
        lastAnswerCorrect = false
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

    /// What the achievement rules look at.
    func facts() -> GameFacts {
        GameFacts(
            kind: mode.runKind,
            config: config,
            correct: correctCount,
            misses: missCount,
            totalTime: mode == .timed ? totalTime() : rawElapsed(),
            bestStreak: bestStreak,
            voiceCorrect: voiceCorrectCount
        )
    }

    func makeEntry(playerName: String, date: Date = Date()) -> LeaderboardEntry? {
        guard phase == .finished, let kind = mode.runKind else { return nil }
        let timed = kind == .timed
        return LeaderboardEntry(
            date: date,
            playerName: playerName,
            totalTime: timed ? totalTime() : rawElapsed(),
            rawTime: rawElapsed(),
            misses: missCount,
            penaltySeconds: timed ? config.penaltySeconds : 0,
            config: config,
            kind: kind,
            score: timed ? nil : correctCount
        )
    }
}

extension RunKind {
    var mode: GameSession.Mode {
        switch self {
        case .timed: .timed
        case .quiz: .quiz
        case .madMinute: .madMinute
        }
    }

    /// "20 questions · +2s per miss", "20 questions · one try each", "60 seconds · one try each"
    func detail(for config: GameConfig) -> String {
        switch self {
        case .timed: config.timedDetail
        case .quiz: config.quizDetail
        case .madMinute: config.madMinuteDetail
        }
    }

    var name: String {
        switch self {
        case .timed: "Timed"
        case .quiz: "Quiz"
        case .madMinute: "Mad minute"
        }
    }

    /// Same symbols as the home screen's mode cards.
    var icon: String {
        switch self {
        case .timed: "stopwatch"
        case .quiz: "checklist"
        case .madMinute: "bolt.fill"
        }
    }

    /// Order of the sections on the Leaderboards screen.
    static let displayOrder: [RunKind] = [.timed, .quiz, .madMinute]
}

extension Double {
    /// "12.34s"
    var secondsLabel: String { String(format: "%.2fs", self) }
}
