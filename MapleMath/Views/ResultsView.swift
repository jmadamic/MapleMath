import SwiftUI

/// End of a run: your time or score, where it ranks, what to practise, and this board's top 10.
struct ResultsView: View {
    let entry: LeaderboardEntry
    let rank: Int
    var missed: [MissedQuestion] = []
    /// Achievements this run earned for the first time, best tier only.
    var earned: [Achievement] = []
    let onPlayAgain: () -> Void
    let onDone: () -> Void

    @Environment(LeaderboardStore.self) private var leaderboards

    var body: some View {
        let board = leaderboards.board(for: entry.boardKey)
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 8) {
                    Text(headline(boardSize: board.count))
                        .font(Theme.rounded(.title2, weight: .bold))
                        .foregroundStyle(rank == 1 ? Theme.maple : Theme.ink)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    Text(entry.scoreLabel)
                        .font(.system(size: 88, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(accent)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .accessibilityLabel(bigLabel)
                    Text(breakdown)
                        .font(Theme.rounded(.body, weight: .medium))
                        .foregroundStyle(Theme.inkSoft)
                        .multilineTextAlignment(.center)
                    Text("\(entry.config.title) · \(detail)")
                        .font(Theme.rounded(.subheadline))
                        .foregroundStyle(Theme.inkSoft)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 32)

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) { buttons }.frame(minWidth: 420)
                    VStack(spacing: 12) { buttons }
                }

                if !earned.isEmpty {
                    earnedCard
                }

                if !missed.isEmpty {
                    practiseCard
                }

                VStack(alignment: .leading, spacing: 0) {
                    Text(entry.isScored ? "Top scores for this setup" : "Top times for this setup")
                        .font(Theme.rounded(.headline, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .padding(16)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(Array(board.prefix(10).enumerated()), id: \.element.id) { index, run in
                        Divider().overlay(Theme.cardBorder)
                        ScoreRow(rank: index + 1, entry: run, highlight: run.id == entry.id)
                    }
                    if rank > 10 {
                        Divider().overlay(Theme.cardBorder)
                        ScoreRow(rank: rank, entry: entry, highlight: true)
                    }
                }
                .card()
            }
            .padding(20)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { AdBanner() }
    }

    @ViewBuilder
    private var buttons: some View {
        Button("Play again", action: onPlayAgain)
            .buttonStyle(ChunkyButtonStyle(fill: accent, foreground: onAccent))
        Button("Done", action: onDone)
            .buttonStyle(ChunkyButtonStyle(fill: Theme.card, foreground: Theme.ink))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Theme.cardBorder))
    }

    private var earnedCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(earned.count == 1 ? "New achievement" : "\(earned.count) new achievements")
                .font(Theme.rounded(.headline, weight: .bold))
                .foregroundStyle(Theme.ink)
                .padding(16)
                .accessibilityAddTraits(.isHeader)
            ForEach(earned) { achievement in
                Divider().overlay(Theme.cardBorder)
                NewAchievementRow(achievement: achievement)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
            }
        }
        .card()
    }

    /// "Questions to practise": every one-try question that was answered wrongly.
    private var practiseCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("To practise")
                .font(Theme.rounded(.headline, weight: .bold))
                .foregroundStyle(Theme.ink)
                .padding(16)
                .accessibilityAddTraits(.isHeader)
            ForEach(missed) { miss in
                Divider().overlay(Theme.cardBorder)
                HStack {
                    Text("\(miss.question.text) = \(miss.question.answer)")
                        .font(Theme.rounded(.title3, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text("you said \(miss.given)")
                        .font(Theme.rounded(.subheadline))
                        .foregroundStyle(Theme.inkSoft)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(miss.question.spokenText) is \(miss.question.answer). You said \(miss.given)")
            }
        }
        .card()
    }

    private var accent: Color {
        switch entry.runKind {
        case .timed: Theme.syrup
        case .quiz: Theme.quiz
        case .madMinute: Theme.pine
        }
    }

    private var onAccent: Color {
        switch entry.runKind {
        case .timed: Theme.onSyrup
        case .quiz: Theme.onQuiz
        case .madMinute: Theme.onPine
        }
    }

    private var detail: String { entry.runKind.detail(for: entry.config) }

    private var bigLabel: String {
        switch entry.runKind {
        case .timed: String(format: "%.2f seconds", entry.totalTime)
        case .quiz: "\(entry.score ?? 0) out of \(entry.config.questionCount)"
        case .madMinute: "\(entry.score ?? 0) right"
        }
    }

    private func headline(boardSize: Int) -> String {
        if entry.runKind == .quiz, entry.score == entry.config.questionCount { return "Perfect score!" }
        if boardSize == 1 { return "First time on the board!" }
        if rank == 1 { return entry.isScored ? "New best score!" : "New best time!" }
        return "#\(rank) of \(boardSize) on this board"
    }

    private var breakdown: String {
        switch entry.runKind {
        case .quiz:
            if entry.misses == 0 { return "Every question right first time." }
            return "\(entry.misses) to practise"
        case .madMinute:
            let total = (entry.score ?? 0) + entry.misses
            if entry.misses == 0 { return "\(total) answered in 60 seconds, none wrong." }
            return "\(total) answered in 60 seconds, \(entry.misses) wrong"
        case .timed:
            return timedBreakdown
        }
    }

    private var timedBreakdown: String {
        if entry.misses == 0 { return "\(entry.rawTime.secondsLabel) with no misses. Perfect!" }
        let miss = entry.misses == 1 ? "1 miss" : "\(entry.misses) misses"
        guard entry.penaltySeconds > 0 else { return "\(entry.rawTime.secondsLabel) on the clock, \(miss)" }
        return "\(entry.rawTime.secondsLabel) on the clock + \(miss) × \(GameConfig.formatPenalty(entry.penaltySeconds))s"
    }
}

struct ScoreRow: View {
    let rank: Int
    let entry: LeaderboardEntry
    var highlight = false

    var body: some View {
        HStack(spacing: 14) {
            Text("\(rank)")
                .font(Theme.rounded(.headline, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(rank == 1 ? Theme.onMaple : Theme.ink)
                .frame(width: 36, height: 36)
                .background(rank == 1 ? Theme.maple : Theme.paper, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.playerName)
                    .font(Theme.rounded(.body, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(entry.date.scoreStamp)
                    .font(Theme.rounded(.footnote))
                    .foregroundStyle(Theme.inkSoft)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(entry.scoreLabel)
                    .font(Theme.rounded(.title3, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                Text(missText)
                    .font(Theme.rounded(.footnote))
                    .foregroundStyle(entry.misses == 0 ? Theme.correct : Theme.inkSoft)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(highlight ? Theme.syrup.opacity(0.12) : .clear)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Rank \(rank), \(entry.playerName), \(spokenResult), \(missText), \(entry.date.scoreStamp)\(highlight ? ", this run" : "")")
    }

    private var missText: String {
        if entry.isScored {
            return entry.misses == 0 ? "none wrong" : "\(entry.misses) wrong"
        }
        return entry.misses == 0 ? "no misses" : entry.misses == 1 ? "1 miss" : "\(entry.misses) misses"
    }

    private var spokenResult: String {
        switch entry.runKind {
        case .timed: String(format: "%.2f seconds", entry.totalTime)
        case .quiz: "\(entry.score ?? 0) out of \(entry.config.questionCount)"
        case .madMinute: "\(entry.score ?? 0) right"
        }
    }
}
