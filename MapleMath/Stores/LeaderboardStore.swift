import Foundation
import Observation

/// Which kind of game a leaderboard run came from.
enum RunKind: String, Codable, Hashable {
    /// Fixed number of questions, fastest total time wins.
    case timed
    /// Fixed number of questions, one try each, no clock; most right wins.
    case quiz
    /// 60 seconds, one try each; most right wins.
    case madMinute
}

/// One finished timed run, quiz or mad minute.
struct LeaderboardEntry: Codable, Identifiable, Hashable {
    var id = UUID()
    var date: Date
    var playerName: String
    /// Clock time plus miss penalties — what the board is ranked by.
    var totalTime: Double
    /// Clock time only.
    var rawTime: Double
    var misses: Int
    var penaltySeconds: Double
    var config: GameConfig
    /// nil means timed: every run saved before quizzes existed decodes as timed.
    var kind: RunKind? = nil
    /// Quiz and mad minute: questions answered right. nil for timed runs.
    var score: Int? = nil

    var runKind: RunKind { kind ?? .timed }
    var isScored: Bool { runKind != .timed }

    var boardKey: String {
        switch runKind {
        case .timed: config.leaderboardKey
        case .quiz: config.quizKey
        case .madMinute: config.madMinuteKey
        }
    }

    /// Quiz "17/20", mad minute "23 right"; timed runs show their time instead.
    var scoreLabel: String {
        switch runKind {
        case .quiz: "\(score ?? 0)/\(config.questionCount)"
        case .madMinute: "\(score ?? 0) right"
        case .timed: totalTime.secondsLabel
        }
    }
}

/// A leaderboard is every run that shares a `GameConfig.leaderboardKey`.
struct Leaderboard: Identifiable, Hashable {
    let key: String
    let config: GameConfig
    let entries: [LeaderboardEntry]   // best first

    var id: String { key }
    var best: LeaderboardEntry? { entries.first }
    var kind: RunKind { entries.first?.runKind ?? .timed }
    var lastPlayed: Date { entries.map(\.date).max() ?? .distantPast }
}

/// All leaderboards, stored as one JSON file in Application Support on this device.
@MainActor @Observable
final class LeaderboardStore {
    private(set) var entries: [LeaderboardEntry] = []
    /// Runs kept per board; lower-ranked runs beyond this are dropped.
    static let maxPerBoard = 100

    private let fileURL: URL

    init(fileURL: URL? = nil) {
        self.fileURL = fileURL ?? Self.defaultURL
        load()
    }

    static var defaultURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("leaderboards.json")
    }

    /// Timed: fastest total first. Quiz and mad minute: most right first, then fewest
    /// wrong. Remaining ties go to whoever did it first.
    static func ranked(_ entries: [LeaderboardEntry]) -> [LeaderboardEntry] {
        entries.sorted { lhs, rhs in
            if lhs.isScored {
                let l = lhs.score ?? 0, r = rhs.score ?? 0
                if l != r { return l > r }
                if lhs.misses != rhs.misses { return lhs.misses < rhs.misses }
            } else if lhs.totalTime != rhs.totalTime {
                return lhs.totalTime < rhs.totalTime
            }
            return lhs.date < rhs.date
        }
    }

    func board(for key: String) -> [LeaderboardEntry] {
        Self.ranked(entries.filter { $0.boardKey == key })
    }

    var boards: [Leaderboard] {
        Dictionary(grouping: entries, by: \.boardKey)
            .map { key, runs in
                let ranked = Self.ranked(runs)
                // Name the board after its most recent run's config (they're equivalent).
                let config = runs.max(by: { $0.date < $1.date })!.config
                return Leaderboard(key: key, config: config, entries: ranked)
            }
            .sorted { $0.lastPlayed > $1.lastPlayed }
    }

    func best(for key: String) -> LeaderboardEntry? { board(for: key).first }

    /// Saves the run and returns its 1-based rank on its board.
    @discardableResult
    func record(_ entry: LeaderboardEntry) -> Int {
        entries.append(entry)
        let ranked = board(for: entry.boardKey)
        if ranked.count > Self.maxPerBoard {
            let dropped = Set(ranked.dropFirst(Self.maxPerBoard).map(\.id))
            entries.removeAll { dropped.contains($0.id) }
        }
        save()
        return (ranked.firstIndex { $0.id == entry.id } ?? ranked.count) + 1
    }

    func delete(_ entry: LeaderboardEntry) {
        entries.removeAll { $0.id == entry.id }
        save()
    }

    func clearBoard(_ key: String) {
        entries.removeAll { $0.boardKey == key }
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        entries = (try? decoder.decode([LeaderboardEntry].self, from: data)) ?? []
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try encoder.encode(entries).write(to: fileURL, options: .atomic)
        } catch {
            print("Maple Math: couldn't save leaderboards: \(error)")
        }
    }
}
