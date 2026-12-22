import SwiftUI

struct GameView: View {
    let mode: GameSession.Mode
    let config: GameConfig

    @Environment(AppSettings.self) private var settings
    @Environment(LeaderboardStore.self) private var leaderboards
    @Environment(AchievementStore.self) private var achievements
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var session: GameSession?
    @State private var listener = SpeechAnswerListener()
    @State private var result: (entry: LeaderboardEntry, rank: Int, missed: [MissedQuestion], earned: [Achievement])?
    @State private var shake = 0
    @State private var penaltyFlash = 0
    @State private var confirmingQuit = false
    /// The last spoken answer, flashed with a tick or cross so you can see what was heard.
    @State private var voiceResult: VoiceResult?
    @FocusState private var keyboardFocused: Bool

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            if let session {
                content(session)
            }
        }
        .onAppear { if session == nil { startNewGame() } }
        .onDisappear {
            if let session, session.mode == .practice {
                achievements.recordPractice(session.facts(), player: settings.displayName)
            }
            session?.stop()
            listener.stop()
        }
        .task {
            listener.configure { value in handleAnswer(value) }
            if settings.voiceEnabled {
                listener.settleDelay = settings.voiceSettleDelay
                await listener.start()
                syncListener()
            }
        }
        .confirmationDialog("Stop this run?", isPresented: $confirmingQuit, titleVisibility: .visible) {
            Button("Stop and leave", role: .destructive) { dismiss() }
            Button("Keep going", role: .cancel) {}
        } message: {
            Text("Unfinished runs don't go on the leaderboard.")
        }
    }

    @ViewBuilder
    private func content(_ session: GameSession) -> some View {
        switch session.phase {
        case .countdown(let n):
            VStack(spacing: 0) {
                topBar(session)
                Spacer()
                CountdownView(number: n, color: session.mode == .madMinute ? Theme.pine : Theme.syrup)
                Spacer()
            }
        case .playing:
            playingView(session)
        case .finished:
            if let result {
                ResultsView(entry: result.entry, rank: result.rank, missed: result.missed, earned: result.earned, onPlayAgain: startNewGame, onDone: { dismiss() })
            }
        }
    }

    // MARK: Playing

    private func playingView(_ session: GameSession) -> some View {
        GeometryReader { geo in
            let sideBySide = geo.size.width > geo.size.height && geo.size.width > 700
            VStack(spacing: 0) {
                topBar(session)
                if sideBySide {
                    HStack(spacing: 32) {
                        questionArea(session)
                            .frame(maxWidth: .infinity)
                        controls(session)
                            .frame(width: min(geo.size.width * 0.42, 460))
                    }
                    .padding(.horizontal, 32)
                    .padding(.bottom, 24)
                } else {
                    VStack(spacing: 16) {
                        questionArea(session)
                            .frame(maxHeight: .infinity)
                        controls(session)
                            .frame(maxWidth: 520)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
                }
            }
        }
        // Hardware keyboard (iPad Magic Keyboard, etc.)
        .focusable()
        .focused($keyboardFocused)
        .focusEffectDisabled()
        .onAppear { keyboardFocused = true }
        .onKeyPress(phases: .down) { press in handleKey(press, session) }
        .onChange(of: session.question.id) {
            syncListener()
            // VoiceOver users can't see the sum change; tell them.
            var lead = session.lastAnswerCorrect ? "Correct. " : ""
            if session.mode == .madMinute, !session.lastAnswerCorrect, let miss = session.lastMissed {
                lead = "Not quite, \(miss.question.spokenText) is \(miss.question.answer). "
            }
            AccessibilityNotification.Announcement(lead + "Next: \(session.question.spokenText)").post()
        }
        .onAppear {
            AccessibilityNotification.Announcement("Go! \(session.question.spokenText)").post()
        }
        .onChange(of: session.missCount) { reactToMiss(session) }
        .sensoryFeedback(.success, trigger: session.correctCount)
        .sensoryFeedback(.error, trigger: session.missCount)
    }

    private func topBar(_ session: GameSession) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                Button {
                    if session.mode != .practice, session.phase != .finished, session.correctCount + session.missCount > 0 {
                        confirmingQuit = true
                    } else {
                        dismiss()
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 17, weight: .bold))
                        .frame(width: 44, height: 44)
                        .background(Theme.card, in: Circle())
                        .overlay(Circle().strokeBorder(Theme.cardBorder))
                }
                .foregroundStyle(Theme.ink)
                .accessibilityLabel(session.mode == .practice ? "Finish practice" : "Quit")

                VStack(alignment: .leading, spacing: 2) {
                    Text(session.mode.title)
                        .font(Theme.rounded(.headline, weight: .bold))
                        .foregroundStyle(Theme.ink)
                    Text(config.title)
                        .font(Theme.rounded(.subheadline))
                        .foregroundStyle(Theme.inkSoft)
                        .lineLimit(1)
                }
                Spacer()
                switch session.mode {
                case .timed: ClockView(session: session, penaltyFlash: penaltyFlash)
                case .practice: PracticeStats(session: session)
                case .quiz: QuizStats(session: session)
                case .madMinute: MinuteClock(session: session)
                }
            }
            if session.mode == .timed || session.mode == .quiz {
                ProgressView(value: session.progress) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .tint(session.mode == .quiz ? Theme.quiz : Theme.syrup)
                .accessibilityLabel("Progress")
                .accessibilityValue(session.mode == .quiz
                    ? "Question \(min(session.answeredCount + 1, config.questionCount)) of \(config.questionCount)"
                    : "\(session.correctCount) of \(config.questionCount) answered")
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    private func questionArea(_ session: GameSession) -> some View {
        VStack(spacing: 20) {
            Spacer(minLength: 0)
            Text(session.question.text)
                .font(.system(size: 120, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.3)
                .id(session.question.id)
                .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
                .accessibilityLabel("\(session.question.spokenText) equals")
                .accessibilityAddTraits(.updatesFrequently)

            AnswerBox(
                text: session.isRevealed ? String(session.question.answer) : session.typed,
                state: session.isRevealed ? .revealed : (session.lastWrongValue != nil && session.typed.isEmpty ? .wrong : .normal),
                shake: shake
            )

            // Reserve the line's height so the question doesn't jump when feedback appears.
            ZStack {
                Text(" ").font(Theme.rounded(.headline, weight: .semibold)).accessibilityHidden(true)
                feedbackLine(session)
            }

            if settings.voiceEnabled {
                // The result badge sits over the status pill, which keeps its space so nothing jumps.
                ZStack {
                    VoiceStatus(listener: listener)
                        .opacity(voiceResult == nil ? 1 : 0)
                    if let voiceResult {
                        VoiceResultBadge(result: voiceResult)
                            .transition(reduceMotion ? .opacity : .scale(scale: 0.8).combined(with: .opacity))
                    }
                }
                .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: voiceResult)
            }
            Spacer(minLength: 0)
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: session.question.id)
    }

    @ViewBuilder
    private func feedbackLine(_ session: GameSession) -> some View {
        if session.mode == .quiz, session.isRevealed, let wrong = session.lastWrongValue {
            Text("Not \(wrong). It's \(session.question.answer).")
                .font(Theme.rounded(.headline, weight: .semibold))
                .foregroundStyle(Theme.wrong)
        } else if session.mode == .madMinute, let miss = session.lastMissed {
            Text("Oops: \(miss.question.text) = \(miss.question.answer)")
                .font(Theme.rounded(.headline, weight: .semibold))
                .foregroundStyle(Theme.wrong)
        } else if session.isRevealed {
            Text("The answer is \(session.question.answer). You'll get it next time!")
                .font(Theme.rounded(.headline, weight: .semibold))
                .foregroundStyle(Theme.inkSoft)
        } else if !session.mode.isOneTry, let wrong = session.lastWrongValue {
            Text(session.mode == .timed && config.penaltySeconds > 0
                 ? "Not \(wrong). Try again (+\(GameConfig.formatPenalty(config.penaltySeconds))s)"
                 : "Not \(wrong). Try again!")
                .font(Theme.rounded(.headline, weight: .semibold))
                .foregroundStyle(Theme.wrong)
        } else if session.mode != .timed, session.streak >= 3 {
            Text("\(session.streak) in a row!")
                .font(Theme.rounded(.headline, weight: .bold))
                .foregroundStyle(Theme.correct)
        }
    }

    private func controls(_ session: GameSession) -> some View {
        VStack(spacing: 12) {
            if session.isRevealed {
                Button(session.mode == .quiz && session.answeredCount >= config.questionCount ? "See my score" : "Next question") {
                    session.nextAfterReveal()
                }
                    .buttonStyle(ChunkyButtonStyle())
                    .keyboardShortcut(.defaultAction)
            } else {
                KeypadView(
                    showsSign: config.allowsNegativeAnswers,
                    showsGo: !session.autoCheck,
                    canGo: Int(session.typed) != nil,
                    onDigit: { session.appendDigit($0) },
                    onBackspace: { session.backspace() },
                    onSign: { session.toggleSign() },
                    onGo: { session.submitTyped() }
                )
                if session.mode == .practice {
                    Button("Show me the answer") { session.revealAnswer() }
                        .font(Theme.rounded(.body, weight: .semibold))
                        .foregroundStyle(Theme.maple)
                        .frame(minHeight: 44)
                }
            }
        }
    }

    // MARK: Input plumbing

    private func reactToMiss(_ session: GameSession) {
        guard session.missCount > 0 else { return }
        if reduceMotion {
            shake += 1
        } else {
            withAnimation(.linear(duration: 0.4)) { shake += 1 }
        }
        if session.mode == .timed, config.penaltySeconds > 0 { penaltyFlash += 1 }
        switch session.mode {
        case .quiz:
            AccessibilityNotification.Announcement("Not quite. The answer is \(session.question.answer).").post()
        case .madMinute:
            break   // announced with the next question
        case .practice, .timed:
            AccessibilityNotification.Announcement("Not quite. Try again.").post()
        }
    }

    /// Answers from the voice listener.
    private func handleAnswer(_ value: Int) {
        guard let session else { return }
        let outcome = session.submit(value, byVoice: true)
        guard outcome != .ignored else { return }
        let result = VoiceResult(value: value, correct: outcome == .correct)
        voiceResult = result
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            if voiceResult == result { voiceResult = nil }
        }
    }

    private func handleKey(_ press: KeyPress, _ session: GameSession) -> KeyPress.Result {
        #if DEBUG
        // Simulator testing: "v" sends the typed number down the voice path (no mic needed);
        // "=" answers the current question correctly (for App Store screenshots).
        if press.characters == "v", let value = Int(session.typed) {
            session.clear()
            handleAnswer(value)
            return .handled
        }
        if press.characters == "=" {
            session.submit(session.question.answer)
            return .handled
        }
        #endif
        if let digit = Int(press.characters), (0...9).contains(digit) {
            session.appendDigit(digit)
        } else if press.key == .delete {
            session.backspace()
        } else if press.characters == "-" {
            session.toggleSign()
        } else if press.key == .return {
            if session.isRevealed { session.nextAfterReveal() } else {
                session.submitTyped()
            }
        } else if press.key == .escape {
            session.clear()
        } else {
            return .ignored
        }
        return .handled
    }

    private func syncListener() {
        guard let session else { return }
        if session.phase == .playing { listener.listen(for: session.question) } else { listener.pause() }
    }

    // MARK: Lifecycle

    private func startNewGame() {
        session?.stop()
        result = nil
        let s = GameSession(mode: mode, config: config, autoCheck: settings.autoCheck)
        session = s
        s.begin()
        observePhase(s)
    }

    /// Watch for the countdown ending and the game finishing (keypad finishes are
    /// caught here too, since they happen inside the session).
    private func observePhase(_ s: GameSession) {
        withObservationTracking {
            _ = s.phase
        } onChange: {
            Task { @MainActor in
                guard s === session else { return }
                syncListener()
                if s.phase == .finished { finish(s) }
                if s.phase != .finished { observePhase(s) }
            }
        }
    }

    private func finish(_ s: GameSession) {
        guard result == nil, let entry = s.makeEntry(playerName: settings.displayName) else { return }
        listener.pause()
        let rank = leaderboards.record(entry)
        let earned = achievements.record(s.facts(), player: entry.playerName, date: entry.date).bestPerTrack
        result = (entry, rank, s.missed, earned)
        var message = switch entry.runKind {
        case .timed: "Finished in \(String(format: "%.2f", entry.totalTime)) seconds"
        case .quiz: "You got \(entry.score ?? 0) out of \(config.questionCount)"
        case .madMinute: "Time's up! You got \(entry.score ?? 0) right"
        }
        if !earned.isEmpty {
            message += ". New \(earned.count == 1 ? "achievement" : "achievements"): \(earned.map(\.name).joined(separator: ", "))"
        }
        AccessibilityNotification.Announcement(message).post()
    }
}

// MARK: - Pieces

private struct CountdownView: View {
    let number: Int
    var color = Theme.syrup
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 12) {
            Text("Get ready")
                .font(Theme.rounded(.title2, weight: .semibold))
                .foregroundStyle(Theme.inkSoft)
            Text("\(number)")
                .font(.system(size: 160, weight: .heavy, design: .rounded))
                .foregroundStyle(color)
                .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                .animation(.snappy, value: number)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Starting in \(number)")
    }
}

private struct ClockView: View {
    let session: GameSession
    let penaltyFlash: Int
    @State private var showPenalty = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.05)) { context in
            Text(session.totalTime(at: context.date).secondsLabel)
                .font(Theme.rounded(.title, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(Theme.syrup)
        }
        .overlay(alignment: .bottomTrailing) {
            if showPenalty {
                Text("+\(GameConfig.formatPenalty(session.config.penaltySeconds))s")
                    .font(Theme.rounded(.subheadline, weight: .heavy))
                    .foregroundStyle(Theme.wrong)
                    .offset(y: 22)
                    .transition(.opacity)
            }
        }
        .onChange(of: penaltyFlash) {
            withAnimation(.easeOut(duration: 0.15)) { showPenalty = true }
            Task {
                try? await Task.sleep(for: .seconds(0.9))
                withAnimation(.easeIn(duration: 0.3)) { showPenalty = false }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Time")
        .accessibilityValue(String(format: "%.1f seconds", session.totalTime()))
    }
}

/// Mad minute: seconds left, counting down, plus how many are right so far.
private struct MinuteClock: View {
    let session: GameSession

    var body: some View {
        HStack(spacing: 14) {
            VStack(spacing: 0) {
                Text("\(session.correctCount)")
                    .font(Theme.rounded(.title2, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                    .contentTransition(.numericText())
                Text("right")
                    .font(Theme.rounded(.caption, weight: .semibold))
                    .foregroundStyle(Theme.inkSoft)
            }
            TimelineView(.periodic(from: .now, by: 0.1)) { context in
                let left = session.remaining(at: context.date)
                Text("\(Int(left.rounded(.up)))s")
                    .font(Theme.rounded(.title, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(left <= 10 ? Theme.wrong : Theme.pine)
                    .frame(minWidth: 64, alignment: .trailing)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(session.correctCount) right, \(Int(session.remaining().rounded(.up))) seconds left")
    }
}

/// Quiz: which question you're on and how many are right.
private struct QuizStats: View {
    let session: GameSession

    var body: some View {
        HStack(spacing: 14) {
            stat(value: "\(session.correctCount)", label: "right")
            stat(value: "\(min(session.answeredCount + (session.isRevealed ? 0 : 1), session.config.questionCount))/\(session.config.questionCount)", label: "question")
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(session.correctCount) right out of \(session.answeredCount) so far")
    }

    private func stat(value: String, label: String) -> some View {
        VStack(spacing: 0) {
            Text(value)
                .font(Theme.rounded(.title2, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .contentTransition(.numericText())
            Text(label)
                .font(Theme.rounded(.caption, weight: .semibold))
                .foregroundStyle(Theme.inkSoft)
        }
    }
}

private struct PracticeStats: View {
    let session: GameSession

    var body: some View {
        HStack(spacing: 14) {
            stat(value: "\(session.correctCount)", label: "done")
            stat(value: "\(session.streak)", label: "streak")
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(session.correctCount) answered, streak \(session.streak), best streak \(session.bestStreak)")
    }

    private func stat(value: String, label: String) -> some View {
        VStack(spacing: 0) {
            Text(value)
                .font(Theme.rounded(.title2, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .contentTransition(.numericText())
            Text(label)
                .font(Theme.rounded(.caption, weight: .semibold))
                .foregroundStyle(Theme.inkSoft)
        }
    }
}

private struct AnswerBox: View {
    enum Look { case normal, wrong, revealed }
    let text: String
    let state: Look
    let shake: Int

    var body: some View {
        Text(text.isEmpty ? "?" : text.replacingOccurrences(of: "-", with: "−"))
            .font(.system(size: 72, weight: .heavy, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(text.isEmpty ? Theme.inkSoft.opacity(0.5) : Theme.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .frame(minWidth: 180, minHeight: 104)
            .padding(.horizontal, 24)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: state == .normal ? 1.5 : 3)
            )
            .modifier(ShakeEffect(animatableData: CGFloat(shake)))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Your answer")
            .accessibilityValue(text.isEmpty ? "empty" : text)
    }

    private var borderColor: Color {
        switch state {
        case .normal: Theme.cardBorder
        case .wrong: Theme.wrong
        case .revealed: Theme.syrup
        }
    }
}

private struct ShakeEffect: GeometryEffect {
    var animatableData: CGFloat
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 10 * sin(animatableData * .pi * 4), y: 0))
    }
}

struct VoiceResult: Equatable {
    let id = UUID()
    let value: Int
    let correct: Bool
}

/// "✓ 63" in green or "✗ 54" in red, shown briefly after a spoken answer.
private struct VoiceResultBadge: View {
    let result: VoiceResult

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: result.correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                .accessibilityHidden(true)
            Text(String(result.value).replacingOccurrences(of: "-", with: "−"))
                .monospacedDigit()
        }
        .font(Theme.rounded(.title2, weight: .heavy))
        .foregroundStyle(result.correct ? Theme.correct : Theme.wrong)
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .background(Theme.card, in: Capsule())
        .overlay(Capsule().strokeBorder(result.correct ? Theme.correct : Theme.wrong, lineWidth: 2))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Heard \(result.value), \(result.correct ? "correct" : "not right")")
    }
}

private struct VoiceStatus: View {
    let listener: SpeechAnswerListener

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .symbolEffect(.pulse, isActive: listener.state == .listening)
                .accessibilityHidden(true)
            Text(message)
                .lineLimit(1)
        }
        .font(Theme.rounded(.subheadline, weight: .semibold))
        .foregroundStyle(listener.state == .listening ? Theme.maple : Theme.inkSoft)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Theme.card, in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.cardBorder))
        .accessibilityElement(children: .combine)
    }

    private var icon: String {
        switch listener.state {
        case .listening: "mic.fill"
        case .starting: "mic"
        default: "mic.slash"
        }
    }

    private var message: String {
        switch listener.state {
        case .off: "Voice is off"
        case .starting: "Starting microphone…"
        case .listening: listener.heard.isEmpty ? "Listening… say your answer" : "Heard: \(listener.heard)"
        case .denied: "Allow Microphone and Speech in Settings to answer by voice"
        case .unavailable(let why): why
        }
    }
}
