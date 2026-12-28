import SwiftUI

/// Every setup that has runs, grouped into Timed, Quiz and Mad minute sections, most recently played first.
struct LeaderboardsView: View {
    @Environment(LeaderboardStore.self) private var leaderboards

    var body: some View {
        let boards = leaderboards.boards
        Group {
            if boards.isEmpty {
                ContentUnavailableView(
                    "No scores yet",
                    systemImage: "trophy",
                    description: Text("Finish a timed challenge, quiz or mad minute and it shows up here, dated, so you can try to beat it.")
                )
            } else {
                // One section per mode (Timed, Quiz, Mad minute); boards in each, most recent first.
                List {
                    ForEach(RunKind.displayOrder, id: \.self) { kind in
                        let section = boards.filter { $0.kind == kind }
                        if !section.isEmpty {
                            Section {
                                ForEach(section) { board in
                                    row(board)
                                }
                            } header: {
                                Label(kind.name, systemImage: kind.icon)
                                    .font(Theme.rounded(.headline, weight: .bold))
                                    .foregroundStyle(Theme.ink)
                                    .textCase(nil)
                                    .accessibilityAddTraits(.isHeader)
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .readableListWidth()
            }
        }
        .background(Theme.paper.ignoresSafeArea())
        .navigationTitle("Leaderboards")
    }

    private func row(_ board: Leaderboard) -> some View {
        NavigationLink {
            LeaderboardDetailView(boardKey: board.key, config: board.config, kind: board.kind)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(board.config.title)
                    .font(Theme.rounded(.headline, weight: .bold))
                    .foregroundStyle(Theme.ink)
                Text("\(board.config.rangeDetail) · \(board.kind.detail(for: board.config))")
                    .font(Theme.rounded(.subheadline))
                    .foregroundStyle(Theme.inkSoft)
                if let best = board.best {
                    Text("Best \(best.scoreLabel) by \(best.playerName) · \(board.entries.count) \(board.entries.count == 1 ? "run" : "runs")")
                        .font(Theme.rounded(.subheadline, weight: .semibold))
                        .foregroundStyle(Theme.syrup)
                }
            }
            .padding(.vertical, 4)
        }
        .listRowBackground(Theme.card)
    }
}

struct LeaderboardDetailView: View {
    let boardKey: String
    let config: GameConfig
    var kind: RunKind = .timed

    @Environment(LeaderboardStore.self) private var leaderboards
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss
    @State private var confirmingClear = false
    @State private var launch: GameLaunch?
    /// nil = everyone
    @State private var playerFilter: String?

    var body: some View {
        let all = leaderboards.board(for: boardKey)
        let names = Array(Set(all.map(\.playerName))).sorted()
        let entries = playerFilter.map { name in all.filter { $0.playerName == name } } ?? all
        List {
            Section {
                Button {
                    settings.config = config
                    launch = GameLaunch(mode: kind.mode)
                } label: {
                    Label("Play this setup", systemImage: "play.fill")
                        .font(Theme.rounded(.body, weight: .semibold))
                }
            } footer: {
                Text("\(config.rangeDetail) · \(kind.detail(for: config))")
            }

            if names.count > 1 {
                Section {
                    Picker("Show runs for", selection: $playerFilter) {
                        Text("Everyone").tag(String?.none)
                        ForEach(names, id: \.self) { Text($0).tag(String?.some($0)) }
                    }
                }
            }

            Section(playerFilter.map { "\($0)'s runs" } ?? "Runs") {
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    ScoreRow(rank: index + 1, entry: entry)
                        .listRowInsets(EdgeInsets())
                }
                .onDelete { offsets in
                    for i in offsets { leaderboards.delete(entries[i]) }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .readableListWidth()
        .background(Theme.paper.ignoresSafeArea())
        .navigationTitle("\(kind.name): \(config.title)")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Clear this board", systemImage: "trash", role: .destructive) { confirmingClear = true }
                } label: {
                    Label("More", systemImage: "ellipsis.circle")
                }
            }
        }
        .confirmationDialog("Clear all \(all.count) runs on this board?", isPresented: $confirmingClear, titleVisibility: .visible) {
            Button("Clear board", role: .destructive) {
                leaderboards.clearBoard(boardKey)
                dismiss()
            }
        } message: {
            Text("This can't be undone.")
        }
        .fullScreenCover(item: $launch) { launch in
            GameView(mode: launch.mode, config: config)
        }
    }
}
