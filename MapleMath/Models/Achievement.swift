import Foundation

/// Everything the achievement rules need to know about one game.
struct GameFacts {
    /// nil for practice, which has no end and no score.
    var kind: RunKind?
    var config: GameConfig
    /// Questions answered right.
    var correct: Int
    var misses: Int
    /// Clock plus penalties, as shown on the results screen.
    var totalTime: Double = 0
    /// Longest run of questions right first time.
    var bestStreak = 0
    /// Right answers that were spoken.
    var voiceCorrect = 0

    /// Fewest right answers that count where a tiny game would make it too easy.
    static let minimumCorrect = 10

    var hasEnoughCorrect: Bool { correct >= Self.minimumCorrect }

    /// A finished game with nothing wrong. Sitting out a mad minute doesn't count.
    var isPerfect: Bool { kind != nil && misses == 0 && hasEnoughCorrect }

    /// The table drilled, when the game was a single times table.
    var singleTable: Int? {
        config.operations == [.multiply] && config.tables.count == 1 ? config.tables.first : nil
    }

    /// True when the setup isn't one of the home screen's presets with the default
    /// settings. Compares board keys, so only settings that matter to this game count.
    var isCustomSetup: Bool {
        func key(_ c: GameConfig) -> String {
            switch kind {
            case .timed: c.leaderboardKey
            case .quiz: c.quizKey
            case .madMinute, nil: c.madMinuteKey
            }
        }
        let presets = Preset.main + GameConfig.tableChoices.map(Preset.table)
        return !presets.contains { key($0.applied(to: GameConfig())) == key(config) }
    }
}

extension GameFacts {
    /// Facts from a saved run. Voice use and streaks aren't saved with a run, but a run
    /// with no misses must have been one unbroken streak.
    init(entry: LeaderboardEntry) {
        let correct = entry.score ?? entry.config.questionCount
        // 0.5 s was the default penalty when older runs were played, so it isn't a custom choice.
        var config = entry.config
        if config.penaltySeconds == 0.5 { config.penaltySeconds = GameConfig.defaultPenalty }
        self.init(
            kind: entry.runKind,
            config: config,
            correct: correct,
            misses: entry.misses,
            totalTime: entry.totalTime,
            bestStreak: entry.misses == 0 ? correct : 0
        )
    }
}

/// Running totals for one player, across every game they've played.
struct PlayerStats: Codable, Equatable {
    var correct = 0
    /// Finished games by `RunKind.rawValue`.
    var finished: [String: Int] = [:]
    var perfectGames = 0
    var voiceCorrect = 0
    var customGames = 0
    var negativeCorrect = 0
    /// Different days played on.
    var days = 0
    var lastDay = ""
    /// Single tables finished in a quiz or timed challenge with nothing wrong.
    var masteredTables: Set<Int> = []

    var finishedGames: Int { finished.values.reduce(0, +) }
    /// How many times every kind of game has been finished.
    var fullSets: Int { RunKind.displayOrder.map { finished[$0.rawValue] ?? 0 }.min() ?? 0 }

    mutating func add(_ game: GameFacts, date: Date, calendar: Calendar = .current) {
        correct += game.correct
        voiceCorrect += game.voiceCorrect
        if let kind = game.kind { finished[kind.rawValue, default: 0] += 1 }
        if game.isPerfect { perfectGames += 1 }
        if game.hasEnoughCorrect, game.isCustomSetup { customGames += 1 }
        if game.config.allowsNegativeAnswers { negativeCorrect += game.correct }
        if game.isPerfect, game.kind != .madMinute, let table = game.singleTable { masteredTables.insert(table) }
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        let day = "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
        if day != lastDay {
            days += 1
            lastDay = day
        }
    }

    init() {}

    /// Tolerant of missing fields, so totals added later start from zero.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        correct = try c.decodeIfPresent(Int.self, forKey: .correct) ?? 0
        finished = try c.decodeIfPresent([String: Int].self, forKey: .finished) ?? [:]
        perfectGames = try c.decodeIfPresent(Int.self, forKey: .perfectGames) ?? 0
        voiceCorrect = try c.decodeIfPresent(Int.self, forKey: .voiceCorrect) ?? 0
        customGames = try c.decodeIfPresent(Int.self, forKey: .customGames) ?? 0
        negativeCorrect = try c.decodeIfPresent(Int.self, forKey: .negativeCorrect) ?? 0
        days = try c.decodeIfPresent(Int.self, forKey: .days) ?? 0
        lastDay = try c.decodeIfPresent(String.self, forKey: .lastDay) ?? ""
        masteredTables = try c.decodeIfPresent(Set<Int>.self, forKey: .masteredTables) ?? []
    }
}

enum Tier: String, CaseIterable, Identifiable, Comparable {
    case bronze, silver, gold, platinum

    var id: String { rawValue }
    var name: String { rawValue.capitalized }
    var index: Int { Self.allCases.firstIndex(of: self)! }

    static func < (lhs: Tier, rhs: Tier) -> Bool { lhs.index < rhs.index }
}

/// One goal with four tiers. Raw values are saved, so never rename them.
enum AchievementTrack: String, CaseIterable, Identifiable {
    case questions, games, days, streak, allRounder
    case perfectQuiz, cleanTimed, cleanMinute, perfectGames, tables
    case quickTen, speed, longHaul, madMinute
    case voice, handsFree
    case custom, negatives

    var id: String { rawValue }

    enum Group: String, CaseIterable, Identifiable {
        case milestones = "Milestones"
        case perfect = "Perfect"
        case speed = "Speed"
        case voice = "Voice"
        case custom = "Your own rules"
        var id: String { rawValue }

        var tracks: [AchievementTrack] { AchievementTrack.allCases.filter { $0.group == self } }
    }

    var group: Group {
        switch self {
        case .questions, .games, .days, .streak, .allRounder: .milestones
        case .perfectQuiz, .cleanTimed, .cleanMinute, .perfectGames, .tables: .perfect
        case .quickTen, .speed, .longHaul, .madMinute: .speed
        case .voice, .handsFree: .voice
        case .custom, .negatives: .custom
        }
    }

    var title: String {
        switch self {
        case .questions: "Sum total"
        case .games: "Regular"
        case .days: "Day by day"
        case .streak: "On a roll"
        case .allRounder: "All-rounder"
        case .perfectQuiz: "Perfect quiz"
        case .cleanTimed: "Fast and flawless"
        case .cleanMinute: "Spotless minute"
        case .perfectGames: "Perfectionist"
        case .tables: "Table master"
        case .quickTen: "Quick ten"
        case .speed: "Speedy twenty"
        case .longHaul: "Long haul"
        case .madMinute: "Mad dash"
        case .voice: "Say it out loud"
        case .handsFree: "Hands free"
        case .custom: "House rules"
        case .negatives: "Below zero"
        }
    }

    var icon: String {
        switch self {
        case .questions: "sum"
        case .games: "flag.checkered"
        case .days: "calendar"
        case .streak: "flame.fill"
        case .allRounder: "square.grid.2x2.fill"
        case .perfectQuiz: "star.fill"
        case .cleanTimed: "checkmark.seal.fill"
        case .cleanMinute: "sparkles"
        case .perfectGames: "crown.fill"
        case .tables: "multiply"
        case .quickTen: "hare.fill"
        case .speed: "stopwatch.fill"
        case .longHaul: "mountain.2.fill"
        case .madMinute: "bolt.fill"
        case .voice: "mic.fill"
        case .handsFree: "hand.raised.fill"
        case .custom: "slider.horizontal.3"
        case .negatives: "plus.forwardslash.minus"
        }
    }

    /// Targets for bronze, silver, gold and platinum, easiest first. Speed tracks are
    /// seconds to beat, so theirs go down.
    private var targets: [Int] {
        switch self {
        case .questions: [100, 500, 2500, 10000]
        case .games: [5, 25, 100, 250]
        case .days: [3, 10, 30, 100]
        case .streak: [10, 25, 50, 100]
        case .allRounder: [1, 5, 15, 50]
        case .perfectQuiz, .cleanTimed: [10, 20, 30, 50]
        case .cleanMinute: [10, 20, 30, 40]
        case .perfectGames: [3, 10, 25, 50]
        case .tables: [1, 4, 8, 12]
        case .quickTen: [30, 20, 15, 10]
        case .speed: [60, 45, 30, 20]
        case .longHaul: [180, 120, 90, 60]
        case .madMinute: [10, 20, 30, 40]
        case .voice: [1, 50, 250, 1000]
        case .handsFree: [10, 20, 30, 50]
        case .custom: [1, 10, 25, 50]
        case .negatives: [10, 100, 500, 1000]
        }
    }

    func target(for tier: Tier) -> Int { targets[tier.index] }

    /// How to earn a tier.
    func detail(for tier: Tier) -> String {
        let n = target(for: tier)
        let count = n.formatted()
        switch self {
        case .questions: return "Get \(count) questions right in total."
        case .games: return "Finish \(count) games."
        case .days: return "Play on \(count) different days."
        case .streak: return "Get \(count) right in a row, first try, in one game."
        case .allRounder:
            return n == 1 ? "Finish a quiz, a timed challenge and a mad minute."
                : "Finish \(count) quizzes, \(count) timed challenges and \(count) mad minutes."
        case .perfectQuiz: return "Get every question right in a quiz of \(count) or more."
        case .cleanTimed: return "Finish a timed challenge of \(count) or more with no misses."
        case .cleanMinute: return "Get \(count) right in a mad minute, with none wrong."
        case .perfectGames: return "Finish \(count) games with nothing wrong."
        case .tables:
            return n == 1 ? "Finish a quiz or timed challenge on one times table with nothing wrong."
                : "Finish a quiz or timed challenge with nothing wrong on \(n == 12 ? "all 12" : "\(count) different") times tables."
        case .quickTen: return "Finish a timed challenge of 10 or more in under \(count) seconds."
        case .speed: return "Finish a timed challenge of 20 or more in under \(count) seconds."
        case .longHaul: return "Finish a timed challenge of 50 in under \(count) seconds."
        case .madMinute: return "Get \(count) right in a mad minute."
        case .voice: return n == 1 ? "Get an answer right by saying it." : "Say \(count) right answers in total."
        case .handsFree: return "Get \(count) or more right in one game, saying every answer."
        case .custom:
            return n == 1 ? "Get 10 right in a setup you customised." : "Get 10 right in a customised setup, \(count) times."
        case .negatives: return "Get \(count) right with negative answers turned on."
        }
    }

    /// The running total for tracks that build up over time; nil for ones earned in a single game.
    func total(in stats: PlayerStats) -> Int? {
        switch self {
        case .questions: stats.correct
        case .games: stats.finishedGames
        case .days: stats.days
        case .allRounder: stats.fullSets
        case .perfectGames: stats.perfectGames
        case .tables: stats.masteredTables.count
        case .voice: stats.voiceCorrect
        case .custom: stats.customGames
        case .negatives: stats.negativeCorrect
        case .streak, .perfectQuiz, .cleanTimed, .cleanMinute, .quickTen, .speed, .longHaul, .madMinute, .handsFree: nil
        }
    }

    /// `stats` must already include `game`.
    func isEarned(_ tier: Tier, by game: GameFacts, stats: PlayerStats) -> Bool {
        let n = target(for: tier)
        if let total = total(in: stats) { return total >= n }
        func timed(atLeast questions: Int) -> Bool {
            game.kind == .timed && game.config.questionCount >= questions && game.totalTime < Double(n)
        }
        switch self {
        case .streak: return game.bestStreak >= n
        case .perfectQuiz: return game.kind == .quiz && game.misses == 0 && game.correct >= n
        case .cleanTimed: return game.kind == .timed && game.misses == 0 && game.correct >= n
        case .cleanMinute: return game.kind == .madMinute && game.misses == 0 && game.correct >= n
        case .quickTen: return timed(atLeast: 10)
        case .speed: return timed(atLeast: 20)
        case .longHaul: return timed(atLeast: 50)
        case .madMinute: return game.kind == .madMinute && game.correct >= n
        case .handsFree: return game.correct >= n && game.voiceCorrect == game.correct
        default: return false   // running totals, handled above
        }
    }
}

/// One tier of one track: something a player can earn once.
struct Achievement: Identifiable, Hashable {
    let track: AchievementTrack
    let tier: Tier

    var id: String { "\(track.rawValue).\(tier.rawValue)" }
    var name: String { "\(track.title), \(tier.name.lowercased())" }
    var detail: String { track.detail(for: tier) }

    static let all = AchievementTrack.allCases.flatMap { track in
        Tier.allCases.map { Achievement(track: track, tier: $0) }
    }
}

extension [Achievement] {
    /// Just the best tier of each track, so a run that earns gold outright isn't shown three times.
    var bestPerTrack: [Achievement] {
        filter { a in !contains { $0.track == a.track && $0.tier > a.tier } }
    }
}
