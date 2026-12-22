import Foundation
import Observation

/// Who has earned what, stored as one JSON file in Application Support on this device.
/// Awards are permanent: deleting a leaderboard run or a player doesn't take them away.
@MainActor @Observable
final class AchievementStore {
    /// One player's record. Awards are keyed by `Achievement.id` as plain strings, so ones
    /// this version doesn't know still load and are saved back.
    struct Record: Codable, Equatable {
        var stats = PlayerStats()
        var awards: [String: Date] = [:]
    }

    private struct SaveFile: Codable {
        var players: [String: Record] = [:]
        /// Set once runs from before achievements existed have been counted.
        var pastRunsCredited = false
    }

    private var file = SaveFile()
    /// Earned in practice, which has no results screen; Home shows these until they're seen.
    private(set) var unseen: [Achievement] = []

    private let fileURL: URL

    init(fileURL: URL? = nil) {
        self.fileURL = fileURL ?? LeaderboardStore.defaultURL
            .deletingLastPathComponent().appendingPathComponent("achievements.json")
        load()
    }

    func stats(for player: String) -> PlayerStats { file.players[player]?.stats ?? PlayerStats() }

    func earnedDate(_ achievement: Achievement, by player: String) -> Date? {
        file.players[player]?.awards[achievement.id]
    }

    func earnedCount(by player: String, tier: Tier? = nil) -> Int {
        Achievement.all.filter { (tier == nil || $0.tier == tier) && earnedDate($0, by: player) != nil }.count
    }

    var playerNames: Set<String> { Set(file.players.keys) }

    /// Adds this game to the player's totals and returns the achievements it newly earned.
    @discardableResult
    func record(_ game: GameFacts, player: String, date: Date = Date()) -> [Achievement] {
        let new = add(game, player: player, date: date)
        save()
        return new
    }

    /// Practice: awards what was earned and holds it for Home to show.
    func recordPractice(_ game: GameFacts, player: String) {
        guard game.correct > 0 else { return }
        unseen += record(game, player: player)
    }

    func markSeen() { unseen = [] }

    /// Counts the runs already on the leaderboards, dated when they were played. Happens
    /// once: totals would double if it ran again.
    func creditPastRuns(_ entries: [LeaderboardEntry]) {
        guard !file.pastRunsCredited else { return }
        for entry in entries.sorted(by: { $0.date < $1.date }) {
            _ = add(GameFacts(entry: entry), player: entry.playerName, date: entry.date)
        }
        file.pastRunsCredited = true
        save()
    }

    private func add(_ game: GameFacts, player: String, date: Date) -> [Achievement] {
        guard game.correct > 0 else { return [] }
        var record = file.players[player] ?? Record()
        record.stats.add(game, date: date)
        let new = Achievement.all.filter {
            record.awards[$0.id] == nil && $0.track.isEarned($0.tier, by: game, stats: record.stats)
        }
        for achievement in new { record.awards[achievement.id] = date }
        file.players[player] = record
        return new
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            file = try decoder.decode(SaveFile.self, from: data)
        } catch {
            // Keep the unreadable file; the next save would otherwise replace it.
            print("Maple Math: couldn't read achievements: \(error)")
            try? data.write(to: fileURL.appendingPathExtension("unreadable"))
        }
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try encoder.encode(file).write(to: fileURL, options: .atomic)
        } catch {
            print("Maple Math: couldn't save achievements: \(error)")
        }
    }
}
