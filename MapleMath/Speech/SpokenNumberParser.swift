import Foundation

/// Pulls whole numbers out of a speech transcript: "63", "sixty three",
/// "sixty-three", "one hundred and eight", "negative four", plus the usual
/// homophones the recogniser hands back for short answers ("for", "to", "ate").
enum SpokenNumberParser {
    private static let units: [String: Int] = [
        "zero": 0, "oh": 0, "nought": 0,
        "one": 1, "won": 1,
        "two": 2, "to": 2, "too": 2,
        "three": 3,
        "four": 4, "for": 4, "fore": 4,
        "five": 5, "six": 6, "seven": 7,
        "eight": 8, "ate": 8,
        "nine": 9,
    ]
    private static let teens: [String: Int] = [
        "ten": 10, "eleven": 11, "twelve": 12, "thirteen": 13, "fourteen": 14,
        "fifteen": 15, "sixteen": 16, "seventeen": 17, "eighteen": 18, "nineteen": 19,
    ]
    private static let tens: [String: Int] = [
        "twenty": 20, "thirty": 30, "forty": 40, "fourty": 40, "fifty": 50,
        "sixty": 60, "seventy": 70, "eighty": 80, "ninety": 90,
    ]

    private enum Last { case none, unit, teen, tens, hundred, and }

    static func numbers(in text: String) -> [Int] {
        var cleaned = text.lowercased()
        // "1,000" → "1000"
        cleaned = cleaned.replacingOccurrences(of: #"(?<=\d),(?=\d)"#, with: "", options: .regularExpression)
        // Keep letters, digits and minus signs; everything else separates words.
        cleaned = String(cleaned.map { $0.isLetter || $0.isNumber || $0 == "-" ? $0 : " " })

        var tokens: [String] = []
        for raw in cleaned.split(separator: " ") {
            let word = String(raw)
            if word.hasPrefix("-"), Int(word) != nil {
                tokens.append(word)   // "-4"
            } else {
                tokens += word.split(separator: "-").map(String.init)   // "sixty-three"
            }
        }

        var result: [Int] = []
        var current: Int?
        var currentNegative = false
        var negativePending = false
        var last = Last.none

        func flush() {
            if let c = current { result.append(currentNegative ? -c : c) }
            current = nil
            currentNegative = false
            last = .none
        }
        func start(_ value: Int, _ kind: Last) {
            flush()
            current = value
            currentNegative = negativePending
            negativePending = false
            last = kind
        }

        for token in tokens {
            if let value = Int(token) {
                flush()
                result.append(negativePending ? -abs(value) : value)
                negativePending = false
            } else if token == "negative" || token == "minus" {
                flush()
                negativePending = true
            } else if let u = units[token] {
                if let c = current, [.tens, .hundred, .and].contains(last) {
                    current = c + u
                    last = .unit
                } else {
                    start(u, .unit)
                }
            } else if let t = teens[token] {
                if let c = current, [.hundred, .and].contains(last) {
                    current = c + t
                    last = .teen
                } else {
                    start(t, .teen)
                }
            } else if let t = tens[token] {
                if let c = current, [.hundred, .and].contains(last) {
                    current = c + t
                    last = .tens
                } else {
                    start(t, .tens)
                }
            } else if token == "hundred" {
                if let c = current, c < 100, last != .hundred {
                    current = c * 100
                    last = .hundred
                } else {
                    start(100, .hundred)
                }
            } else if token == "and", last == .hundred {
                last = .and
            } else if token == "a", current == nil {
                continue   // "a hundred"
            } else {
                flush()
                negativePending = false
            }
        }
        flush()
        return result
    }

    /// The last number said — the answer is usually what comes last
    /// ("nine times seven is sixty three").
    static func lastNumber(in text: String) -> Int? { numbers(in: text).last }
}
