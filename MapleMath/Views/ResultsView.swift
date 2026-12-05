import SwiftUI

/// End of a timed run: your time, where it ranks, and this board's top 10.
struct ResultsView: View {
    let entry: LeaderboardEntry
    let rank: Int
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
                    Text(entry.totalTime.secondsLabel)
                        .font(.system(size: 88, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Theme.syrup)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .accessibilityLabel(String(format: "%.2f seconds", entry.totalTime))
                    Text(breakdown)
                        .font(Theme.rounded(.body, weight: .medium))
                        .foregroundStyle(Theme.inkSoft)
                        .multilineTextAlignment(.center)
                    Text("\(entry.config.title) · \(entry.config.timedDetail)")
                        .font(Theme.rounded(.subheadline))
                        .foregroundStyle(Theme.inkSoft)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 32)

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) { buttons }.frame(minWidth: 420)
                    VStack(spacing: 12) { buttons }
                }

                VStack(alignment: .leading, spacing: 0) {
                    Text("Top times for this setup")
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
    }

    @ViewBuilder
    private var buttons: some View {
        Button("Play again", action: onPlayAgain)
            .buttonStyle(ChunkyButtonStyle(fill: Theme.syrup, foreground: Theme.onSyrup))
        Button("Done", action: onDone)
            .buttonStyle(ChunkyButtonStyle(fill: Theme.card, foreground: Theme.ink))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Theme.cardBorder))
    }

    private func headline(boardSize: Int) -> String {
        if boardSize == 1 { return "First time on the board!" }
        if rank == 1 { return "New best time!" }
        return "#\(rank) of \(boardSize) on this board"
    }

    private var breakdown: String {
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
                Text(entry.totalTime.secondsLabel)
                    .font(Theme.rounded(.title3, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                Text(entry.misses == 0 ? "no misses" : entry.misses == 1 ? "1 miss" : "\(entry.misses) misses")
                    .font(Theme.rounded(.footnote))
                    .foregroundStyle(entry.misses == 0 ? Theme.correct : Theme.inkSoft)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(highlight ? Theme.syrup.opacity(0.12) : .clear)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Rank \(rank), \(entry.playerName), \(String(format: "%.2f", entry.totalTime)) seconds, \(entry.misses) misses, \(entry.date.scoreStamp)\(highlight ? ", this run" : "")")
    }
}
