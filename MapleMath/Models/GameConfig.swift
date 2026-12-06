import Foundation

/// The three kinds of question Maple Math asks.
enum MathOperation: String, Codable, CaseIterable, Identifiable, Hashable, Comparable {
    case add, subtract, multiply

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .add: "+"
        case .subtract: "−"
        case .multiply: "×"
        }
    }

    /// How VoiceOver reads the operator.
    var spokenName: String {
        switch self {
        case .add: "plus"
        case .subtract: "minus"
        case .multiply: "times"
        }
    }

    var title: String {
        switch self {
        case .add: "Addition"
        case .subtract: "Subtraction"
        case .multiply: "Multiplication"
        }
    }

    func apply(_ a: Int, _ b: Int) -> Int {
        switch self {
        case .add: a + b
        case .subtract: a - b
        case .multiply: a * b
        }
    }

    private var order: Int {
        switch self {
        case .add: 0
        case .subtract: 1
        case .multiply: 2
        }
    }

    static func < (lhs: MathOperation, rhs: MathOperation) -> Bool { lhs.order < rhs.order }
}

/// An inclusive range of whole numbers that can't end up backwards.
struct NumberRange: Codable, Hashable {
    var lower: Int
    var upper: Int

    var closed: ClosedRange<Int> { min(lower, upper)...max(lower, upper) }
    var label: String { "\(closed.lowerBound)–\(closed.upperBound)" }
}

/// Everything that decides which questions come up and how a timed run is scored.
/// Two runs only share a leaderboard when their `leaderboardKey` matches.
struct GameConfig: Codable, Hashable {
    var operations: Set<MathOperation> = [.add]
    var addRange = NumberRange(lower: 0, upper: 10)
    var subtractRange = NumberRange(lower: 0, upper: 10)
    var allowNegatives = false
    /// Which times tables multiplication draws from (e.g. just `[9]`).
    var tables: Set<Int> = Set(1...12)
    /// What each table is multiplied by.
    var multiplierRange = NumberRange(lower: 0, upper: 12)
    var questionCount = 20
    /// Seconds added to a timed run for each wrong answer. Big enough by default
    /// that guessing quickly never beats working it out.
    var penaltySeconds = GameConfig.defaultPenalty

    static let defaultPenalty = 2.0
    static let questionCountChoices = [10, 20, 30, 50]
    static let penaltyChoices = [0.0, 0.5, 1.0, 2.0, 3.0, 5.0]
    static let tableChoices = Array(1...12)

    init() {}

    var sortedOperations: [MathOperation] { operations.sorted() }

    var isPlayable: Bool {
        !operations.isEmpty && (!operations.contains(.multiply) || !tables.isEmpty)
    }

    var allowsNegativeAnswers: Bool { operations.contains(.subtract) && allowNegatives }

    // MARK: Naming

    var title: String {
        let ops = sortedOperations
        if ops.count > 1 {
            return "Mixed " + ops.map(\.symbol).joined(separator: " ")
        }
        switch ops.first {
        case .add: return "Addition"
        case .subtract: return "Subtraction"
        case .multiply:
            if tables.count == 1, let t = tables.first { return "\(t)× table" }
            if tables == Set(Self.tableChoices) { return "Times tables" }
            return "Times tables " + tablesLabel
        case nil: return "Nothing selected"
        }
    }

    /// Short description of the numbers used, e.g. "0–10 · tables 2, 5, 10 × 0–12".
    var rangeDetail: String {
        sortedOperations.map { op in
            switch op {
            case .add: return "+ \(addRange.label)"
            case .subtract: return "− \(subtractRange.label)" + (allowNegatives ? ", negatives" : "")
            case .multiply: return "× \(tablesLabel) by \(multiplierRange.label)"
            }
        }
        .joined(separator: " · ")
    }

    var timedDetail: String {
        let penalty = penaltySeconds == 0 ? "no miss penalty" : "+\(Self.formatPenalty(penaltySeconds))s per miss"
        return "\(questionCount) questions · \(penalty)"
    }

    var quizDetail: String { "\(questionCount) questions · one try each" }

    static let madMinuteSeconds = 60.0
    var madMinuteDetail: String { "60 seconds · one try each" }

    var tablesLabel: String {
        let sorted = tables.sorted()
        if sorted == Self.tableChoices { return "1–12" }
        // Collapse runs like 2,3,4,5 into 2–5.
        var parts: [String] = []
        var i = 0
        while i < sorted.count {
            var j = i
            while j + 1 < sorted.count, sorted[j + 1] == sorted[j] + 1 { j += 1 }
            parts.append(j - i >= 2 ? "\(sorted[i])–\(sorted[j])" : sorted[i...j].map(String.init).joined(separator: ", "))
            i = j + 1
        }
        return parts.joined(separator: ", ")
    }

    static func formatPenalty(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
    }

    /// Stable identity for leaderboards. Only fields that affect a run are included,
    /// so changing the subtraction range doesn't split a multiplication-only board.
    var leaderboardKey: String {
        (questionParts + ["q\(questionCount)", "p\(Self.formatPenalty(penaltySeconds))"]).joined(separator: "|")
    }

    /// Board identity for quiz (score) runs. No penalty: quizzes aren't timed.
    var quizKey: String {
        (["quiz"] + questionParts + ["q\(questionCount)"]).joined(separator: "|")
    }

    /// Board identity for mad minute runs: only the questions matter.
    var madMinuteKey: String {
        (["mad"] + questionParts).joined(separator: "|")
    }

    private var questionParts: [String] {
        var parts: [String] = []
        for op in sortedOperations {
            switch op {
            case .add: parts.append("add:\(addRange.label)")
            case .subtract: parts.append("sub:\(subtractRange.label):\(allowNegatives ? "neg" : "pos")")
            case .multiply:
                parts.append("mul:t\(tables.sorted().map(String.init).joined(separator: ",")):\(multiplierRange.label)")
            }
        }
        return parts
    }

    // MARK: Codable (tolerant of missing fields so older saves still load)

    enum CodingKeys: String, CodingKey {
        case operations, addRange, subtractRange, allowNegatives, tables, multiplierRange, questionCount, penaltySeconds
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = GameConfig()
        operations = try c.decodeIfPresent(Set<MathOperation>.self, forKey: .operations) ?? d.operations
        addRange = try c.decodeIfPresent(NumberRange.self, forKey: .addRange) ?? d.addRange
        subtractRange = try c.decodeIfPresent(NumberRange.self, forKey: .subtractRange) ?? d.subtractRange
        allowNegatives = try c.decodeIfPresent(Bool.self, forKey: .allowNegatives) ?? d.allowNegatives
        tables = try c.decodeIfPresent(Set<Int>.self, forKey: .tables) ?? d.tables
        multiplierRange = try c.decodeIfPresent(NumberRange.self, forKey: .multiplierRange) ?? d.multiplierRange
        questionCount = try c.decodeIfPresent(Int.self, forKey: .questionCount) ?? d.questionCount
        penaltySeconds = try c.decodeIfPresent(Double.self, forKey: .penaltySeconds) ?? d.penaltySeconds
    }
}

// MARK: - Presets

/// One-tap starting points on the home screen. A preset changes what is asked,
/// never the timed-run settings (question count, penalty).
enum Preset: Hashable, Identifiable {
    case addition, subtraction, multiplication, mixed, table(Int)

    var id: String {
        if case .table(let n) = self { return "table\(n)" }
        return name
    }

    static let main: [Preset] = [.addition, .subtraction, .multiplication, .mixed]

    var name: String {
        switch self {
        case .addition: "Adding"
        case .subtraction: "Taking away"
        case .multiplication: "Times tables"
        case .mixed: "Mix it up"
        case .table(let n): "\(n)× table"
        }
    }

    var symbol: String {
        switch self {
        case .addition: "+"
        case .subtraction: "−"
        case .multiplication: "×"
        case .mixed: "+−×"
        case .table(let n): "\(n)×"
        }
    }

    func applied(to base: GameConfig) -> GameConfig {
        var c = base
        switch self {
        case .addition:
            c.operations = [.add]
        case .subtraction:
            c.operations = [.subtract]
        case .multiplication:
            c.operations = [.multiply]
            c.tables = Set(GameConfig.tableChoices)
        case .mixed:
            c.operations = Set(MathOperation.allCases)
        case .table(let n):
            c.operations = [.multiply]
            c.tables = [n]
        }
        return c
    }

    func matches(_ config: GameConfig) -> Bool {
        switch self {
        case .addition: config.operations == [.add]
        case .subtraction: config.operations == [.subtract]
        case .multiplication: config.operations == [.multiply] && config.tables == Set(GameConfig.tableChoices)
        case .mixed: config.operations == Set(MathOperation.allCases)
        case .table(let n): config.operations == [.multiply] && config.tables == [n]
        }
    }
}
