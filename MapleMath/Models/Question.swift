import Foundation

struct Question: Identifiable, Hashable {
    let id = UUID()
    let a: Int
    let op: MathOperation
    let b: Int

    var answer: Int { op.apply(a, b) }
    var text: String { "\(a) \(op.symbol) \(b)" }
    var spokenText: String { "\(a) \(op.spokenName) \(b)" }

    /// Same sum, ignoring identity — used to avoid asking the same thing twice in a row.
    func isSameProblem(as other: Question) -> Bool {
        a == other.a && b == other.b && op == other.op
    }
}

struct QuestionGenerator {
    let config: GameConfig

    func next<R: RandomNumberGenerator>(after previous: Question?, using rng: inout R) -> Question {
        for _ in 0..<12 {
            let q = make(using: &rng)
            guard let previous, q.isSameProblem(as: previous) else { return q }
        }
        return make(using: &rng)
    }

    func next(after previous: Question?) -> Question {
        var rng = SystemRandomNumberGenerator()
        return next(after: previous, using: &rng)
    }

    private func make<R: RandomNumberGenerator>(using rng: inout R) -> Question {
        let ops = config.sortedOperations.isEmpty ? [MathOperation.add] : config.sortedOperations
        let op = ops.randomElement(using: &rng)!
        switch op {
        case .add:
            let r = config.addRange.closed
            return Question(a: Int.random(in: r, using: &rng), op: .add, b: Int.random(in: r, using: &rng))
        case .subtract:
            let r = config.subtractRange.closed
            var a = Int.random(in: r, using: &rng)
            var b = Int.random(in: r, using: &rng)
            if !config.allowNegatives && a < b { swap(&a, &b) }
            return Question(a: a, op: .subtract, b: b)
        case .multiply:
            let tables = config.tables.isEmpty ? GameConfig.tableChoices : config.tables.sorted()
            let t = tables.randomElement(using: &rng)!
            let m = Int.random(in: config.multiplierRange.closed, using: &rng)
            // Ask both 9 × 7 and 7 × 9 so the table sticks either way round.
            return Bool.random(using: &rng) ? Question(a: t, op: .multiply, b: m) : Question(a: m, op: .multiply, b: t)
        }
    }
}
