import Foundation
import Observation

/// Preferences and the current game setup, saved in UserDefaults on this device.
@MainActor @Observable
final class AppSettings {
    var config: GameConfig { didSet { save(config, key: Keys.config) } }
    /// The player whose times are being recorded right now.
    var playerName: String { didSet { defaults.set(playerName, forKey: Keys.playerName) } }
    /// Everyone who plays on this device, in the order they were added.
    var players: [String] { didSet { defaults.set(players, forKey: Keys.players) } }
    /// Check the answer as soon as enough digits are typed (no Go button).
    var autoCheck: Bool { didSet { defaults.set(autoCheck, forKey: Keys.autoCheck) } }
    var voiceEnabled: Bool { didSet { defaults.set(voiceEnabled, forKey: Keys.voiceEnabled) } }
    /// Seconds a spoken wrong number must stay unchanged before it counts as a miss.
    var voiceSettleDelay: Double { didSet { defaults.set(voiceSettleDelay, forKey: Keys.voiceSettleDelay) } }

    private let defaults: UserDefaults

    private enum Keys {
        static let config = "config.v1"
        static let playerName = "playerName"
        static let players = "players"
        static let autoCheck = "autoCheck"
        static let voiceEnabled = "voiceEnabled"
        static let voiceSettleDelay = "voiceSettleDelay"
        /// Set once the saved penalty has been moved off the old 0.5 s default.
        static let penaltyDefaultV2 = "penaltyDefault.v2"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Keys.config),
           let saved = try? JSONDecoder().decode(GameConfig.self, from: data) {
            var c = saved
            // Snap values a picker can't show to the nearest choice.
            if !GameConfig.questionCountChoices.contains(c.questionCount) {
                c.questionCount = GameConfig.questionCountChoices.min { abs($0 - c.questionCount) < abs($1 - c.questionCount) }!
            }
            if !GameConfig.penaltyChoices.contains(c.penaltySeconds) { c.penaltySeconds = GameConfig.defaultPenalty }
            // 0.5 s used to be the default and made fast guessing pay off. Move anyone
            // still on it to the new default, once; a later choice of 0.5 s sticks.
            if !defaults.bool(forKey: Keys.penaltyDefaultV2), c.penaltySeconds == 0.5 {
                c.penaltySeconds = GameConfig.defaultPenalty
            }
            config = c
        } else {
            config = GameConfig()
        }
        let current = defaults.string(forKey: Keys.playerName) ?? ""
        playerName = current
        var list = defaults.stringArray(forKey: Keys.players) ?? []
        if list.isEmpty, !current.isEmpty { list = [current] }
        players = list
        autoCheck = defaults.object(forKey: Keys.autoCheck) as? Bool ?? true
        voiceEnabled = defaults.bool(forKey: Keys.voiceEnabled)
        voiceSettleDelay = defaults.object(forKey: Keys.voiceSettleDelay) as? Double ?? 1.0
        if !defaults.bool(forKey: Keys.penaltyDefaultV2) {
            save(config, key: Keys.config)
            defaults.set(true, forKey: Keys.penaltyDefaultV2)
        }
    }

    var displayName: String {
        let trimmed = playerName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Player" : trimmed
    }

    // MARK: Players

    /// Adds (or re-selects) a player and makes them current. Names are matched case-insensitively.
    func addPlayer(_ raw: String) {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        if let existing = players.first(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) {
            playerName = existing
        } else {
            players.append(name)
            playerName = name
        }
    }

    /// Removes a player from the picker. Their leaderboard times stay.
    func removePlayer(_ name: String) {
        players.removeAll { $0 == name }
        if playerName == name { playerName = players.first ?? "" }
    }

    private func save<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: key) }
    }
}
