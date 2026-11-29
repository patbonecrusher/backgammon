import BackgammonCore
import Observation
import SwiftUI

/// The player's record against one level of the computer.
struct LevelRecord: Codable, Equatable {
    var matchesWon = 0, matchesLost = 0
    var gamesWon = 0, gamesLost = 0
    var gammonsWon = 0, gammonsLost = 0
    var pointsWon = 0, pointsLost = 0
}

/// What the dice have given one side, so anyone who suspects the computer's luck can check.
struct DiceRecord: Codable, Equatable {
    var rolls = 0, doubles = 0, pips = 0

    mutating func add(_ d1: Int, _ d2: Int) {
        rolls += 1
        if d1 == d2 { doubles += 1 }
        pips += d1 == d2 ? d1 * 4 : d1 + d2
    }

    var averagePips: Double { rolls == 0 ? 0 : Double(pips) / Double(rolls) }
    var doubleShare: Double { rolls == 0 ? 0 : Double(doubles) / Double(rolls) }
}

/// Lifetime statistics, kept in UserDefaults.
@MainActor @Observable
final class StatsStore {
    private struct Saved: Codable {
        var levels: [Int: LevelRecord] = [:]
        var playerDice = DiceRecord(), computerDice = DiceRecord()
    }

    private var saved = Saved() { didSet { if let data = try? JSONEncoder().encode(saved) { defaults.set(data, forKey: "stats") } } }
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: "stats"), let decoded = try? JSONDecoder().decode(Saved.self, from: data) { saved = decoded }
    }

    func record(for level: Level) -> LevelRecord { saved.levels[level.rawValue] ?? LevelRecord() }
    var playerDice: DiceRecord { saved.playerDice }
    var computerDice: DiceRecord { saved.computerDice }
    var isEmpty: Bool { saved.levels.isEmpty && saved.playerDice.rolls == 0 }

    func addRoll(_ d1: Int, _ d2: Int, player: Bool) {
        if player { saved.playerDice.add(d1, d2) } else { saved.computerDice.add(d1, d2) }
    }

    func addGame(_ result: GameResult, level: Level, playerWon: Bool, matchOver: Bool) {
        var record = record(for: level)
        if playerWon {
            record.gamesWon += 1; record.pointsWon += result.points
            if result.kind != .single { record.gammonsWon += 1 }
            if matchOver { record.matchesWon += 1 }
        } else {
            record.gamesLost += 1; record.pointsLost += result.points
            if result.kind != .single { record.gammonsLost += 1 }
            if matchOver { record.matchesLost += 1 }
        }
        saved.levels[level.rawValue] = record
    }

    func reset() { saved = Saved() }
}
