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
        XCTAssertEqual(c.penaltySeconds, 0.5)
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
