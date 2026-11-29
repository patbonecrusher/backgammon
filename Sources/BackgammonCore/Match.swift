import Foundation

public struct Cube: Codable, Sendable, Equatable {
    public var value = 1
    /// Who may double next. Nil while the cube is in the middle.
    public var owner: Side?
}

public enum WinKind: Int, Codable, Sendable, Comparable {
    case single = 1, gammon, backgammon
    public static func < (a: WinKind, b: WinKind) -> Bool { a.rawValue < b.rawValue }
}

public struct GameResult: Codable, Sendable, Equatable {
    public enum Reason: String, Codable, Sendable { case boreOff, droppedDouble, resigned }
    public var winner: Side
    public var kind: WinKind
    public var cube: Int
    public var reason: Reason
    public var points: Int { cube * kind.rawValue }
}

public enum Phase: Codable, Sendable, Equatable {
    /// A new game: each side rolls one die and the higher one starts with those two numbers.
    case opening
    /// The side is on roll and may double first if the cube allows it.
    case rollOrDouble(Side)
    case doubleOffered(by: Side)
    case moving(Side, Int, Int)
    case gameOver
}

/// A match to a number of points: the score, the cube, the Crawford rule and whose turn it is.
public struct Match: Codable, Sendable {
    public let length: Int
    public let cubeEnabled: Bool
    public private(set) var score = [0, 0]
    /// True during the one game, right after a side first gets within a point of winning, in which nobody may double.
    public private(set) var isCrawford = false
    private var crawfordDone = false
    public private(set) var board = Board.start
    public private(set) var cube = Cube()
    public private(set) var phase = Phase.opening
    public private(set) var results: [GameResult] = []
    /// A number from 0 to 1 drawn afresh for each game. The easier levels of the bot only reach for the cube in
    /// games where it is low, so they double in some games and not in others, rather than whenever they are ahead.
    public private(set) var cubeMood: Float? = .random(in: 0..<1)

    public init(length: Int, cubeEnabled: Bool) {
        self.length = max(1, length)
        self.cubeEnabled = cubeEnabled && length > 1
    }

    public func score(_ side: Side) -> Int { score[side.rawValue] }
    public func away(_ side: Side) -> Int { length - score[side.rawValue] }
    public var isPostCrawford: Bool { crawfordDone && !isCrawford }
    public var winner: Side? { Side.allCases.first { score($0) >= length } }
    /// The result of the game just finished, while `phase` is `.gameOver`.
    public var lastResult: GameResult? { phase == .gameOver ? results.last : nil }

    public func canDouble(_ side: Side) -> Bool {
        guard cubeEnabled, !isCrawford, phase == .rollOrDouble(side) else { return false }
        guard cube.owner == nil || cube.owner == side, cube.value < 64 else { return false }
        // No point doubling when the cube already carries enough to win the match.
        return cube.value < away(side)
    }

    /// Rolls for the first move. Returns each side's die; ties are rerolled.
    @discardableResult
    public mutating func rollOpening<G: RandomNumberGenerator>(using rng: inout G) -> (white: Int, black: Int) {
        precondition(phase == .opening)
        var white = 0, black = 0
        repeat { white = Int.random(in: 1...6, using: &rng); black = Int.random(in: 1...6, using: &rng) } while white == black
        phase = .moving(white > black ? .white : .black, max(white, black), min(white, black))
        return (white, black)
    }

    @discardableResult
    public mutating func roll<G: RandomNumberGenerator>(using rng: inout G) -> (Int, Int) {
        guard case .rollOrDouble(let side) = phase else { preconditionFailure("not on roll") }
        let dice = (Int.random(in: 1...6, using: &rng), Int.random(in: 1...6, using: &rng))
        phase = .moving(side, dice.0, dice.1)
        return dice
    }

    public mutating func offerDouble() {
        guard case .rollOrDouble(let side) = phase, canDouble(side) else { preconditionFailure("cannot double") }
        phase = .doubleOffered(by: side)
    }

    public mutating func answerDouble(take: Bool) {
        guard case .doubleOffered(let side) = phase else { preconditionFailure("no double to answer") }
        if take {
            cube = Cube(value: cube.value * 2, owner: side.opponent)
            phase = .rollOrDouble(side)
        } else {
            finish(GameResult(winner: side, kind: .single, cube: cube.value, reason: .droppedDouble))
        }
    }

    /// Plays the mover's whole turn. The steps must come from `Board.plays` or a finished `Turn`.
    public mutating func play(_ steps: [Step]) {
        guard case .moving(let side, _, _) = phase else { preconditionFailure("not moving") }
        for step in steps { board.apply(step, side) }
        if board.winner == side {
            finish(GameResult(winner: side, kind: Match.winKind(board, winner: side), cube: cube.value, reason: .boreOff))
        } else {
            phase = .rollOrDouble(side.opponent)
        }
    }

    /// Gives up the game as a single game, a gammon or a backgammon. The position limits how much can be conceded:
    /// once the loser has borne a checker off it can only be a single game.
    public mutating func resign(_ side: Side, as kind: WinKind) {
        guard phase != .gameOver else { return }
        let most = Match.winKind(board, winner: side.opponent)
        finish(GameResult(winner: side.opponent, kind: min(kind, most), cube: cube.value, reason: .resigned))
    }

    public mutating func startNextGame() {
        guard phase == .gameOver, winner == nil else { return }
        let reachedMatchPoint = Side.allCases.contains { away($0) == 1 }
        isCrawford = cubeEnabled && reachedMatchPoint && !crawfordDone
        if isCrawford { crawfordDone = true }
        board = .start
        cube = Cube()
        cubeMood = .random(in: 0..<1)
        phase = .opening
    }

    private mutating func finish(_ result: GameResult) {
        results.append(result)
        score[result.winner.rawValue] += result.points
        phase = .gameOver
    }

    /// What a win is worth if the game stopped now: a gammon if the loser has borne nothing off, a backgammon if it
    /// also still has a checker on the bar or in the winner's home board.
    public static func winKind(_ board: Board, winner: Side) -> WinKind {
        let loser = winner.opponent
        guard board.off(loser) == 0 else { return .single }
        return board.highest(loser) >= 18 ? .backgammon : .gammon
    }
}
