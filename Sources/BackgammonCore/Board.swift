import Foundation

public enum Side: Int, Codable, Sendable, CaseIterable {
    case white, black
    public var opponent: Side { self == .white ? .black : .white }
}

/// One checker moved by one die.
public struct Step: Hashable, Codable, Sendable {
    /// Lane the checker leaves: 0...23, or `Board.bar`.
    public var from: Int
    /// Lane it lands on: 0...23, or `Step.off` when it is borne off.
    public var to: Int
    public var die: Int
    /// True when it lands on a single opposing checker and sends it to the bar.
    public var hit: Bool

    public static let off = -1

    public init(from: Int, to: Int, die: Int, hit: Bool) {
        self.from = from; self.to = to; self.die = die; self.hit = hit
    }

    var packed: UInt64 { UInt64(from) | UInt64(to + 1) << 5 | UInt64(die) << 10 | (hit ? 1 << 13 : 0) }

    init(packed: UInt64) {
        from = Int(packed & 31); to = Int(packed >> 5 & 31) - 1; die = Int(packed >> 10 & 7); hit = packed >> 13 & 1 == 1
    }
}

/// Where all thirty checkers are.
///
/// Each side numbers the points from its own seat. Lane 0 is that side's ace point (the last point before bearing
/// off), lane 23 its 24-point, lane 24 the bar. A side always moves towards lane 0. One side's lane `i` is the same
/// physical point as the other side's lane `23 - i`.
public struct Board: Hashable, Sendable {
    public static let bar = 24
    static let offLane = 25

    var white = SIMD32<UInt8>()
    var black = SIMD32<UInt8>()

    public init() {}

    /// The standard starting position.
    public static let start: Board = {
        var board = Board()
        for side in Side.allCases {
            board[side, 5] = 5; board[side, 7] = 3; board[side, 12] = 5; board[side, 23] = 2
        }
        return board
    }()

    /// Checkers a side has on a lane (0...23, or `Board.bar`).
    public subscript(side: Side, lane: Int) -> Int {
        get { Int(side == .white ? white[lane] : black[lane]) }
        set { if side == .white { white[lane] = UInt8(newValue) } else { black[lane] = UInt8(newValue) } }
    }

    public func bar(_ side: Side) -> Int { self[side, Board.bar] }
    public func off(_ side: Side) -> Int { self[side, Board.offLane] }

    /// The side that has borne off all fifteen checkers, if any.
    public var winner: Side? { off(.white) == 15 ? .white : off(.black) == 15 ? .black : nil }

    /// Pips a side still has to move to bear everything off.
    public func pips(_ side: Side) -> Int {
        var total = 0
        for lane in 0...24 { total += self[side, lane] * (lane + 1) }
        return total
    }

    /// The highest lane a side occupies (the bar counts as 24), or -1 when everything is off.
    public func highest(_ side: Side) -> Int {
        var lane = 24
        while lane >= 0 && self[side, lane] == 0 { lane -= 1 }
        return lane
    }

    /// True when the two sides have passed each other and can no longer hit or block.
    public var isRace: Bool { highest(.white) + highest(.black) < 23 }

    public func hash(into hasher: inout Hasher) {
        let a = unsafeBitCast(white, to: (UInt64, UInt64, UInt64, UInt64).self)
        let b = unsafeBitCast(black, to: (UInt64, UInt64, UInt64, UInt64).self)
        hasher.combine(a.0); hasher.combine(a.1); hasher.combine(a.2); hasher.combine(a.3)
        hasher.combine(b.0); hasher.combine(b.1); hasher.combine(b.2); hasher.combine(b.3)
    }

    // MARK: Single steps

    /// The step that moves a checker of `side` from `from` with `die`, or nil if the rules forbid it.
    /// This looks at one die only; the rule that as many dice as possible must be played is applied by `plays` and `Turn`.
    public func step(_ side: Side, from: Int, die: Int) -> Step? {
        guard self[side, from] > 0 else { return nil }
        if from != Board.bar && self[side, Board.bar] > 0 { return nil }
        let to = from - die
        if to >= 0 {
            let blockers = self[side.opponent, 23 - to]
            return blockers >= 2 ? nil : Step(from: from, to: to, die: die, hit: blockers == 1)
        }
        // Bearing off: everything must be home, and a die larger than needed only works from the highest point.
        let top = highest(side)
        guard top <= 5, to == -1 || top == from else { return nil }
        return Step(from: from, to: Step.off, die: die, hit: false)
    }

    public mutating func apply(_ step: Step, _ side: Side) {
        self[side, step.from] -= 1
        if step.to == Step.off {
            self[side, Board.offLane] += 1
        } else {
            self[side, step.to] += 1
            if step.hit {
                self[side.opponent, 23 - step.to] -= 1
                self[side.opponent, Board.bar] += 1
            }
        }
    }

    public mutating func revert(_ step: Step, _ side: Side) {
        self[side, step.from] += 1
        if step.to == Step.off {
            self[side, Board.offLane] -= 1
        } else {
            self[side, step.to] -= 1
            if step.hit {
                self[side.opponent, 23 - step.to] += 1
                self[side.opponent, Board.bar] -= 1
            }
        }
    }
}

extension Board: Codable {
    public init(from decoder: Decoder) throws {
        let lanes = try decoder.singleValueContainer().decode([[Int]].self)
        guard lanes.count == 2, lanes.allSatisfy({ $0.count == 26 && $0.reduce(0, +) == 15 && $0.allSatisfy { 0...15 ~= $0 } }) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "not a backgammon position"))
        }
        for side in Side.allCases { for lane in 0..<26 { self[side, lane] = lanes[side.rawValue][lane] } }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(Side.allCases.map { side in (0..<26).map { self[side, $0] } })
    }
}
