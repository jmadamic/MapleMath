import XCTest
@testable import MapleMath

/// Deterministic RNG so question tests are repeatable.
struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

final class QuestionGeneratorTests: XCTestCase {
    func testNineTimesTableOnlyAsksNines() {
        let config = Preset.table(9).applied(to: GameConfig())
        let gen = QuestionGenerator(config: config)
        var rng = SeededGenerator(state: 1)
        var previous: Question?
        for _ in 0..<500 {
            let q = gen.next(after: previous, using: &rng)
            XCTAssertEqual(q.op, .multiply)
            XCTAssertTrue(q.a == 9 || q.b == 9, "\(q.text)")
            XCTAssertTrue((0...12).contains(q.a == 9 ? q.b : q.a))
            previous = q
        }
    }

    func testSubtractionNeverNegativeByDefault() {
        var config = GameConfig()
        config.operations = [.subtract]
        config.subtractRange = NumberRange(lower: 0, upper: 20)
        let gen = QuestionGenerator(config: config)
        var rng = SeededGenerator(state: 2)
        for _ in 0..<500 {
            XCTAssertGreaterThanOrEqual(gen.next(after: nil, using: &rng).answer, 0)
        }
    }

    func testAdditionStaysInRange() {
        var config = GameConfig()
        config.operations = [.add]
        config.addRange = NumberRange(lower: 5, upper: 8)
        let gen = QuestionGenerator(config: config)
        var rng = SeededGenerator(state: 3)
        for _ in 0..<300 {
            let q = gen.next(after: nil, using: &rng)
            XCTAssertTrue((5...8).contains(q.a) && (5...8).contains(q.b))
        }
    }

    func testNoImmediateRepeats() {
        var config = GameConfig()
        config.addRange = NumberRange(lower: 0, upper: 3)
        let gen = QuestionGenerator(config: config)
        var rng = SeededGenerator(state: 4)
        var previous = gen.next(after: nil, using: &rng)
        for _ in 0..<300 {
            let q = gen.next(after: previous, using: &rng)
            XCTAssertFalse(q.isSameProblem(as: previous))
            previous = q
        }
    }
}

final class GameConfigTests: XCTestCase {
    func testLeaderboardKeyIgnoresUnusedOperations() {
        var a = Preset.table(9).applied(to: GameConfig())
        var b = a
        b.addRange = NumberRange(lower: 0, upper: 99)
        XCTAssertEqual(a.leaderboardKey, b.leaderboardKey)
        a.questionCount = 10
        XCTAssertNotEqual(a.leaderboardKey, b.leaderboardKey)
        b.questionCount = 10
        b.penaltySeconds = 1
        XCTAssertNotEqual(a.leaderboardKey, b.leaderboardKey)
    }

    func testTitles() {
        XCTAssertEqual(Preset.table(9).applied(to: GameConfig()).title, "9× table")
        XCTAssertEqual(Preset.addition.applied(to: GameConfig()).title, "Addition")
        XCTAssertEqual(Preset.mixed.applied(to: GameConfig()).title, "Mixed + − ×")
        var c = GameConfig()
        c.operations = [.multiply]
        c.tables = [2, 3, 4, 5, 10]
        XCTAssertEqual(c.tablesLabel, "2–5, 10")
    }

    func testDecodesOldSaveWithMissingFields() throws {
        let json = #"{"operations":["multiply"],"tables":[9]}"#.data(using: .utf8)!
        let c = try JSONDecoder().decode(GameConfig.self, from: json)
        XCTAssertEqual(c.tables, [9])
        XCTAssertEqual(c.questionCount, 20)
        XCTAssertEqual(c.penaltySeconds, 2)
    }

    func testQuizAndMadMinuteKeysIgnoreTimedSettings() {
        var a = GameConfig()
        var b = a
        b.penaltySeconds = 5
        XCTAssertEqual(a.quizKey, b.quizKey)
        XCTAssertEqual(a.madMinuteKey, b.madMinuteKey)
        b.questionCount = 50
        XCTAssertNotEqual(a.quizKey, b.quizKey)
        XCTAssertEqual(a.madMinuteKey, b.madMinuteKey)
        a.operations = [.multiply]
        XCTAssertNotEqual(a.madMinuteKey, b.madMinuteKey)
        // Existing timed board keys must not change format.
        XCTAssertEqual(GameConfig().leaderboardKey, "add:0–10|q20|p2")
    }
}

final class SpokenNumberParserTests: XCTestCase {
    func testParses() {
        let cases: [(String, Int?)] = [
            ("63", 63),
            ("sixty three", 63),
            ("Sixty-three.", 63),
            ("nine times seven is sixty three", 63),
            ("9 × 7 = 63", 63),
            ("twelve", 12),
            ("one hundred and eight", 108),
            ("a hundred", 100),
            ("one hundred twenty", 120),
            ("for", 4),
            ("ate", 8),
            ("negative four", -4),
            ("-4", -4),
            ("zero", 0),
            ("1,000", 1000),
            ("hello", nil),
            ("twenty one", 21),
        ]
        for (text, expected) in cases {
            XCTAssertEqual(SpokenNumberParser.lastNumber(in: text), expected, text)
        }
    }

    func testSeparatesListedNumbers() {
        XCTAssertEqual(SpokenNumberParser.numbers(in: "nine seven"), [9, 7])
        XCTAssertEqual(SpokenNumberParser.numbers(in: "twenty one two"), [21, 2])
    }
}

@MainActor
final class GameSessionTests: XCTestCase {
    private func playingTimed(count: Int = 3, penalty: Double = 0.5) -> GameSession {
        var config = GameConfig()
        config.questionCount = count
        config.penaltySeconds = penalty
        let s = GameSession(mode: .timed, config: config, autoCheck: true)
        s.forceStartForTesting()
        return s
    }

    func testWrongAnswerKeepsQuestionAndAddsPenalty() {
        let s = playingTimed()
        let q = s.question
        XCTAssertEqual(s.submit(q.answer + 1), .wrong)
        XCTAssertEqual(s.question.id, q.id)
        XCTAssertEqual(s.missCount, 1)
        XCTAssertEqual(s.penaltyTotal, 0.5)
        XCTAssertEqual(s.submit(q.answer), .correct)
        XCTAssertNotEqual(s.question.id, q.id)
    }

    func testFinishesAfterQuestionCount() {
        let s = playingTimed(count: 3)
        for _ in 0..<3 { s.submit(s.question.answer) }
        XCTAssertEqual(s.phase, .finished)
        let entry = s.makeEntry(playerName: "Test")
        XCTAssertNotNil(entry)
        XCTAssertEqual(entry?.misses, 0)
        XCTAssertEqual(s.submit(1), .ignored)
    }

    func testAutoCheckFiresAtAnswerLength() {
        let s = playingTimed()
        let answer = s.question.answer
        for ch in String(answer) { s.appendDigit(Int(String(ch))!) }
        XCTAssertEqual(s.correctCount, 1)
    }

    func testQuizOneTryEachThenScore() {
        var config = GameConfig()
        config.questionCount = 3
        let s = GameSession(mode: .quiz, config: config, autoCheck: true)
        XCTAssertEqual(s.phase, .playing)            // no countdown
        s.submit(s.question.answer)                  // 1 right
        let q = s.question
        XCTAssertEqual(s.submit(q.answer + 1), .wrong)
        XCTAssertTrue(s.isRevealed)                  // shows the answer, waits for Next
        XCTAssertEqual(s.submit(q.answer), .ignored) // no second try
        s.nextAfterReveal()
        XCTAssertNotEqual(s.question.id, q.id)
        s.submit(s.question.answer)                  // 3rd answered
        XCTAssertEqual(s.phase, .finished)
        let entry = s.makeEntry(playerName: "A")
        XCTAssertEqual(entry?.runKind, .quiz)
        XCTAssertEqual(entry?.score, 2)
        XCTAssertEqual(entry?.misses, 1)
        XCTAssertEqual(entry?.scoreLabel, "2/3")
        XCTAssertEqual(s.missed.map(\.question.id), [q.id])
    }

    func testQuizEndingOnAWrongAnswerFinishesAfterNext() {
        var config = GameConfig()
        config.questionCount = 1
        let s = GameSession(mode: .quiz, config: config, autoCheck: true)
        s.submit(s.question.answer + 1)
        XCTAssertEqual(s.phase, .playing)
        s.nextAfterReveal()
        XCTAssertEqual(s.phase, .finished)
        XCTAssertEqual(s.makeEntry(playerName: "A")?.score, 0)
    }

    func testMadMinuteMovesOnAfterWrongAndStopsAtTimeUp() {
        let s = GameSession(mode: .madMinute, config: GameConfig(), autoCheck: true)
        if case .countdown = s.phase {} else { XCTFail("mad minute should count down") }
        s.forceStartForTesting()
        let q = s.question
        XCTAssertEqual(s.submit(q.answer + 1), .wrong)
        XCTAssertNotEqual(s.question.id, q.id)       // straight on, no retry
        XCTAssertEqual(s.lastMissed?.question.id, q.id)
        s.submit(s.question.answer)
        s.submit(s.question.answer)
        XCTAssertNil(s.lastMissed)
        s.timeUp()
        XCTAssertEqual(s.phase, .finished)
        XCTAssertEqual(s.submit(1), .ignored)
        let entry = s.makeEntry(playerName: "A")
        XCTAssertEqual(entry?.runKind, .madMinute)
        XCTAssertEqual(entry?.score, 2)
        XCTAssertEqual(entry?.misses, 1)
        XCTAssertEqual(entry?.rawTime, 60)
        XCTAssertEqual(entry?.boardKey, GameConfig().madMinuteKey)
    }

    func testPracticeRevealResetsStreak() {
        let s = GameSession(mode: .practice, config: GameConfig(), autoCheck: false)
        s.submit(s.question.answer)
        XCTAssertEqual(s.streak, 1)
        s.revealAnswer()
        XCTAssertTrue(s.isRevealed)
        XCTAssertEqual(s.streak, 0)
        XCTAssertEqual(s.submit(0), .ignored)
        s.nextAfterReveal()
        XCTAssertFalse(s.isRevealed)
    }
}

@MainActor
final class LeaderboardStoreTests: XCTestCase {
    func testRanksAndPersists() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("lb-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let config = Preset.table(9).applied(to: GameConfig())
        func entry(_ t: Double) -> LeaderboardEntry {
            LeaderboardEntry(date: Date(), playerName: "A", totalTime: t, rawTime: t, misses: 0, penaltySeconds: 0.5, config: config)
        }
        let store = LeaderboardStore(fileURL: url)
        XCTAssertEqual(store.record(entry(20)), 1)
        XCTAssertEqual(store.record(entry(25)), 2)
        XCTAssertEqual(store.record(entry(15)), 1)

        let reloaded = LeaderboardStore(fileURL: url)
        XCTAssertEqual(reloaded.board(for: config.leaderboardKey).map(\.totalTime), [15, 20, 25])
        XCTAssertEqual(reloaded.boards.count, 1)
    }

    func testScoredBoardsRankByScoreThenFewestWrong() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("lb-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let config = GameConfig()
        func entry(_ score: Int, wrong: Int) -> LeaderboardEntry {
            LeaderboardEntry(date: Date(), playerName: "A", totalTime: 60, rawTime: 60, misses: wrong, penaltySeconds: 0, config: config, kind: .madMinute, score: score)
        }
        let store = LeaderboardStore(fileURL: url)
        store.record(entry(20, wrong: 3))
        store.record(entry(25, wrong: 5))
        XCTAssertEqual(store.record(entry(20, wrong: 0)), 2)
        let board = store.board(for: config.madMinuteKey)
        XCTAssertEqual(board.map(\.score), [25, 20, 20])
        XCTAssertEqual(board.map(\.misses), [5, 0, 3])
        XCTAssertTrue(store.board(for: config.leaderboardKey).isEmpty)  // separate from timed
    }

    func testOldEntriesWithoutKindDecodeAsTimed() throws {
        let json = #"[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","date":"2026-12-04T10:00:00Z","playerName":"Sam","totalTime":12.5,"rawTime":11.5,"misses":2,"penaltySeconds":0.5,"config":{"operations":["add"],"penaltySeconds":0.5}}]"#
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let entries = try decoder.decode([LeaderboardEntry].self, from: Data(json.utf8))
        XCTAssertEqual(entries.first?.runKind, .timed)
        XCTAssertNil(entries.first?.score)
        XCTAssertEqual(entries.first?.boardKey, "add:0–10|q20|p0.5")
    }
}

@MainActor
final class PenaltyMigrationTests: XCTestCase {
    private func defaults(savedPenalty: Double?) -> UserDefaults {
        let d = UserDefaults(suiteName: "penalty-\(UUID().uuidString)")!
        if let savedPenalty {
            var c = GameConfig()
            c.penaltySeconds = savedPenalty
            d.set(try! JSONEncoder().encode(c), forKey: "config.v1")
        }
        return d
    }

    func testNewInstallDefaultsToTwoSeconds() {
        XCTAssertEqual(AppSettings(defaults: defaults(savedPenalty: nil)).config.penaltySeconds, 2)
    }

    func testOldDefaultMovesToTwoSecondsOnce() {
        let d = defaults(savedPenalty: 0.5)
        let s = AppSettings(defaults: d)
        XCTAssertEqual(s.config.penaltySeconds, 2)
        s.config.penaltySeconds = 0.5             // chosen again on purpose
        XCTAssertEqual(AppSettings(defaults: d).config.penaltySeconds, 0.5)
    }

    func testOtherSavedPenaltiesAreKept() {
        XCTAssertEqual(AppSettings(defaults: defaults(savedPenalty: 1)).config.penaltySeconds, 1)
    }
}

@MainActor
final class PlayerTests: XCTestCase {
    func testAddSelectRemovePlayers() {
        let defaults = UserDefaults(suiteName: "players-\(UUID().uuidString)")!
        let s = AppSettings(defaults: defaults)
        XCTAssertEqual(s.displayName, "Player")
        s.addPlayer("  Sam ")
        s.addPlayer("Dad")
        XCTAssertEqual(s.players, ["Sam", "Dad"])
        XCTAssertEqual(s.playerName, "Dad")
        s.addPlayer("sam")   // re-selects, no duplicate
        XCTAssertEqual(s.players, ["Sam", "Dad"])
        XCTAssertEqual(s.playerName, "Sam")
        s.removePlayer("Sam")
        XCTAssertEqual(s.playerName, "Dad")
        XCTAssertEqual(AppSettings(defaults: defaults).players, ["Dad"])
    }
}

@MainActor
final class AchievementTests: XCTestCase {
    private var url: URL!
    override func setUp() { url = FileManager.default.temporaryDirectory.appendingPathComponent("ach-\(UUID().uuidString).json") }
    override func tearDown() { try? FileManager.default.removeItem(at: url) }

    /// Tiers of `track` that this one game earns a brand new player.
    private func tiers(_ track: AchievementTrack, _ game: GameFacts) -> [Tier] {
        var stats = PlayerStats()
        stats.add(game, date: Date())
        return Tier.allCases.filter { track.isEarned($0, by: game, stats: stats) }
    }

    private func timed(_ seconds: Double, questions: Int = 20, misses: Int = 1) -> GameFacts {
        var c = GameConfig()
        c.questionCount = questions
        return GameFacts(kind: .timed, config: c, correct: questions, misses: misses, totalTime: seconds)
    }

    private func entry(day: Double, _ kind: RunKind, _ player: String = "Sam") -> LeaderboardEntry {
        LeaderboardEntry(date: Date(timeIntervalSince1970: day * 86400 + 43200), playerName: player, totalTime: 90, rawTime: 90, misses: 2,
                         penaltySeconds: 2, config: GameConfig(), kind: kind, score: kind == .timed ? nil : 5)
    }

    func testAtLeastFiftyWithUniqueIDsAndHarderTiers() {
        XCTAssertGreaterThanOrEqual(Achievement.all.count, 50)
        XCTAssertEqual(Set(Achievement.all.map(\.id)).count, Achievement.all.count)
        for track in AchievementTrack.allCases {
            let targets = Tier.allCases.map(track.target)
            let isSpeed = [.quickTen, .speed, .longHaul].contains(track)
            XCTAssertEqual(targets, isSpeed ? targets.sorted(by: >) : targets.sorted(), track.rawValue)
            XCTAssertEqual(Set(targets).count, 4, track.rawValue)
        }
    }

    func testSpeedLimitsAreStrictAndNeedEnoughQuestions() {
        XCTAssertEqual(tiers(.speed, timed(60)), [])
        XCTAssertEqual(tiers(.speed, timed(59.9)), [.bronze])
        XCTAssertEqual(tiers(.speed, timed(29)), [.bronze, .silver, .gold])
        XCTAssertEqual(tiers(.speed, timed(10, questions: 10)), [])
        XCTAssertEqual(tiers(.quickTen, timed(9.5, questions: 10)), Tier.allCases)
    }

    func testPerfectRules() {
        var quiz = GameFacts(kind: .quiz, config: GameConfig(), correct: 20, misses: 0)
        XCTAssertEqual(tiers(.perfectQuiz, quiz), [.bronze, .silver])
        quiz.correct = 19; quiz.misses = 1
        XCTAssertEqual(tiers(.perfectQuiz, quiz), [])
        XCTAssertEqual(tiers(.cleanTimed, timed(90, questions: 50, misses: 0)), Tier.allCases)
        // Doing nothing for a minute isn't a spotless minute, or a game played.
        let idle = GameFacts(kind: .madMinute, config: GameConfig(), correct: 0, misses: 0)
        XCTAssertEqual(tiers(.cleanMinute, idle), [])
        let store = AchievementStore(fileURL: url)
        store.record(idle, player: "Sam")
        XCTAssertEqual(store.stats(for: "Sam").finishedGames, 0)
    }

    func testTableMasterCountsDifferentTables() {
        let store = AchievementStore(fileURL: url)
        func play(_ table: Int, misses: Int = 0) -> [Achievement] {
            let c = Preset.table(table).applied(to: GameConfig())
            return store.record(GameFacts(kind: .quiz, config: c, correct: 20 - misses, misses: misses), player: "Sam").filter { $0.track == .tables }
        }
        XCTAssertEqual(play(9).map(\.tier), [.bronze])
        XCTAssertEqual(play(9), [])
        XCTAssertEqual(play(8), [])
        XCTAssertEqual(play(7, misses: 1), [])
        XCTAssertEqual(play(6), [])
        XCTAssertEqual(play(5).map(\.tier), [.silver])
    }

    func testCustomSetupIgnoresPresetsAndIrrelevantSettings() {
        func isCustom(_ kind: RunKind?, _ change: (inout GameConfig) -> Void) -> Bool {
            var c = GameConfig()
            change(&c)
            return GameFacts(kind: kind, config: c, correct: 10, misses: 0).isCustomSetup
        }
        XCTAssertFalse(isCustom(.timed) { _ in })
        XCTAssertFalse(isCustom(.quiz) { $0 = Preset.table(9).applied(to: $0) })
        XCTAssertFalse(isCustom(.timed) { $0.subtractRange.upper = 50 })   // adding only
        XCTAssertFalse(isCustom(.madMinute) { $0.questionCount = 50 })     // no fixed count
        XCTAssertTrue(isCustom(.quiz) { $0.questionCount = 50 })
        XCTAssertTrue(isCustom(nil) { $0.addRange.upper = 25 })
        XCTAssertTrue(isCustom(.timed) { $0.operations = [.multiply]; $0.tables = [6, 7, 8] })
    }

    func testVoiceCountsOnlySpokenRightAnswers() {
        let s = GameSession(mode: .practice, config: GameConfig(), autoCheck: false)
        s.submit(s.question.answer + 1, byVoice: true)
        XCTAssertEqual(tiers(.voice, s.facts()), [])
        for _ in 0..<10 { s.submit(s.question.answer, byVoice: true) }
        XCTAssertEqual(tiers(.voice, s.facts()), [.bronze])
        XCTAssertEqual(tiers(.handsFree, s.facts()), [.bronze])
        s.submit(s.question.answer)   // typed
        XCTAssertEqual(tiers(.handsFree, s.facts()), [])
        XCTAssertNil(s.facts().kind)   // practice never counts as a finished game
    }

    func testTotalsBuildUpPerPlayerAndPersist() {
        let store = AchievementStore(fileURL: url)
        for _ in 0..<4 { store.record(timed(90), player: "Sam") }
        XCTAssertEqual(store.record(timed(90), player: "Sam").map(\.id), ["questions.bronze", "games.bronze"])
        XCTAssertEqual(store.record(timed(90), player: "Sam"), [])
        store.record(timed(90), player: "Dad")
        let reloaded = AchievementStore(fileURL: url)
        XCTAssertEqual(reloaded.stats(for: "Sam").correct, 120)
        XCTAssertEqual(reloaded.earnedCount(by: "Sam", tier: .bronze), 2)
        XCTAssertEqual(reloaded.earnedCount(by: "Dad"), 0)
    }

    func testPastRunsAreCreditedOnceWithTheirOwnDates() {
        let runs = [entry(day: 3, .madMinute), entry(day: 1, .timed), entry(day: 2, .quiz), entry(day: 1, .quiz, "Dad")]
        AchievementStore(fileURL: url).creditPastRuns(runs)
        let store = AchievementStore(fileURL: url)
        store.creditPastRuns(runs)
        XCTAssertEqual(store.stats(for: "Sam").finishedGames, 3)
        XCTAssertEqual(store.stats(for: "Sam").days, 3)
        XCTAssertEqual(store.earnedDate(Achievement(track: .allRounder, tier: .bronze), by: "Sam"), runs[0].date)
        XCTAssertNil(store.earnedDate(Achievement(track: .allRounder, tier: .bronze), by: "Dad"))
        XCTAssertTrue(store.unseen.isEmpty)
    }

    func testPastRunsWithTheOldDefaultPenaltyArentCustom() {
        var run = entry(day: 1, .timed)
        run.config.penaltySeconds = 0.5
        XCTAssertFalse(GameFacts(entry: run).isCustomSetup)
        run.config.addRange.upper = 25
        XCTAssertTrue(GameFacts(entry: run).isCustomSetup)
    }

    func testOnlyTheBestNewTierIsShown() {
        let new = AchievementStore(fileURL: url).record(timed(25), player: "Sam")
        XCTAssertEqual(new.filter { $0.track == .speed }.count, 3)
        XCTAssertEqual(new.bestPerTrack.filter { $0.track == .speed }.map(\.tier), [.gold])
    }

    func testUnknownAwardsAndMissingTotalsSurvive() throws {
        let json = #"{"players":{"Sam":{"stats":{"correct":7},"awards":{"future.gold":"2026-12-04T10:00:00Z"}}},"pastRunsCredited":true}"#
        try Data(json.utf8).write(to: url)
        let store = AchievementStore(fileURL: url)
        store.record(timed(90), player: "Sam")
        XCTAssertEqual(store.stats(for: "Sam").correct, 27)
        XCTAssertTrue(try String(contentsOf: url, encoding: .utf8).contains("future.gold"))
    }
}
