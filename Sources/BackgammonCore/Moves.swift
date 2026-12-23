import Foundation

/// A whole turn: the steps played with one roll and the position they lead to.
public struct Play: Sendable {
    public let board: Board
    public let count: Int
    let packed: UInt64

    public var steps: [Step] { (0..<count).map { Step(packed: packed >> (16 * UInt64($0)) & 0xFFFF) } }
}

extension Board {
    /// Every legal way for `side` to play a roll, one entry per distinct resulting position.
    /// Always returns at least one play; when nothing can move it is the empty play.
    public func plays(_ side: Side, _ d1: Int, _ d2: Int) -> [Play] {
        var out: [Play] = []
        var seen = Set<Board>()
        var best = 0

        func leaf(_ board: Board, _ packed: UInt64, _ count: Int) {
            if count > best { best = count; out.removeAll(keepingCapacity: true); seen.removeAll(keepingCapacity: true) }
            if count == best && seen.insert(board).inserted { out.append(Play(board: board, count: count, packed: packed)) }
        }

        if d1 == d2 {
            // Steps with the same die commute, so only sequences with non-increasing sources are tried.
            func recurse(_ board: Board, _ packed: UInt64, _ count: Int, _ maxFrom: Int) {
                if count == 4 { leaf(board, packed, count); return }
                var moved = false
                var from = min(maxFrom, board.highest(side))
                while from >= 0 {
                    if let step = board.step(side, from: from, die: d1) {
                        moved = true
                        var next = board
                        next.apply(step, side)
                        recurse(next, packed | step.packed << (16 * UInt64(count)), count + 1, from)
                    }
                    from -= 1
                }
                if !moved { leaf(board, packed, count) }
            }
            recurse(self, 0, 0, Board.bar)
        } else {
            for (first, second) in [(d1, d2), (d2, d1)] {
                var from = highest(side)
                while from >= 0 {
                    if let step = step(side, from: from, die: first) {
                        var next = self
                        next.apply(step, side)
                        var moved = false
                        var from2 = next.highest(side)
                        while from2 >= 0 {
                            if let step2 = next.step(side, from: from2, die: second) {
                                moved = true
                                var last = next
                                last.apply(step2, side)
                                leaf(last, step.packed | step2.packed << 16, 2)
                            }
                            from2 -= 1
                        }
                        if !moved { leaf(next, step.packed, 1) }
                    }
                    from -= 1
                }
            }
            // When only one die can be played and either would do, it must be the larger.
            if best == 1 {
                let larger = max(d1, d2)
                if out.contains(where: { Step(packed: $0.packed).die == larger }) {
                    out.removeAll { Step(packed: $0.packed).die != larger }
                }
            }
        }
        if out.isEmpty { out.append(Play(board: self, count: 0, packed: 0)) }
        return out
    }

    /// The most dice of `dice` that can be played from here.
    func maxPlayable(_ side: Side, _ dice: [Int]) -> Int {
        guard let firstDie = dice.first else { return 0 }
        var best = 0
        let distinct = dice.count > 1 && dice[1] != firstDie ? [firstDie, dice[1]] : [firstDie]
        for die in distinct {
            var rest = dice
            rest.remove(at: rest.firstIndex(of: die)!)
            var from = highest(side)
            while from >= 0 {
                if let step = step(side, from: from, die: die) {
                    var next = self
                    next.apply(step, side)
                    best = max(best, 1 + next.maxPlayable(side, rest))
                    if best == dice.count { return best }
                }
                from -= 1
            }
        }
        return best
    }
}

/// A turn being played one step at a time, as a person does it: which steps are allowed next, and undo.
public struct Turn: Sendable, Codable {
    public let side: Side
    public let dice: [Int]
    public let start: Board
    public private(set) var board: Board
    /// Dice not yet played. A double starts with four.
    public private(set) var remaining: [Int]
    public private(set) var steps: [Step] = []

    public init(board: Board, side: Side, dice d1: Int, _ d2: Int) {
        self.side = side
        self.dice = [d1, d2]
        self.start = board
        self.board = board
        self.remaining = d1 == d2 ? [d1, d1, d1, d1] : [d1, d2]
    }

    /// The steps allowed now. Empty when the turn is finished, or when the roll cannot be played at all.
    public func legalSteps() -> [Step] {
        let target = board.maxPlayable(side, remaining)
        guard target > 0 else { return [] }
        var distinct = remaining.count > 1 && remaining[1] != remaining[0] ? [remaining[0], remaining[1]] : [remaining[0]]
        var out: [Step] = []
        for die in distinct {
            var rest = remaining
            rest.remove(at: rest.firstIndex(of: die)!)
            for from in stride(from: Board.bar, through: 0, by: -1) {
                guard let step = board.step(side, from: from, die: die) else { continue }
                var next = board
                next.apply(step, side)
                if 1 + next.maxPlayable(side, rest) == target { out.append(step) }
            }
        }
        // When only one die can be played and either would do, it must be the larger.
        if target == 1 && distinct.count == 2 {
            distinct.sort()
            if out.contains(where: { $0.die == distinct[1] }) { out.removeAll { $0.die != distinct[1] } }
        }
        return out
    }

    public var isFinished: Bool { legalSteps().isEmpty }

    /// How many of the remaining dice the rules oblige the mover to play.
    public var owed: Int { board.maxPlayable(side, remaining) }

    /// Lanes with a checker that one of the dice could move, were it not that the play has to use more dice or the larger one.
    public var withheldLanes: Set<Int> {
        let legal = Set(legalSteps().map(\.from))
        return Set((0...Board.bar).filter { lane in
            !legal.contains(lane) && Set(remaining).contains { board.step(side, from: lane, die: $0) != nil }
        })
    }

    public mutating func apply(_ step: Step) {
        board.apply(step, side)
        remaining.remove(at: remaining.firstIndex(of: step.die)!)
        steps.append(step)
    }

    @discardableResult
    public mutating func undo() -> Step? {
        guard let step = steps.popLast() else { return nil }
        board.revert(step, side)
        remaining.append(step.die)
        if remaining.count == 2 && dice[0] != dice[1] { remaining = dice.filter(remaining.contains) }
        return step
    }

    /// Everywhere the checker on `from` can get to this turn, each with the steps that take it there.
    /// When two orders of the dice reach the same place, the one that hits less on the way is kept.
    public func routes(from: Int) -> [(to: Int, steps: [Step])] {
        var found: [(to: Int, steps: [Step])] = []
        func explore(_ turn: Turn, _ lane: Int, _ path: [Step]) {
            for step in turn.legalSteps() where step.from == lane {
                let route = path + [step]
                let hits = route.dropLast().filter(\.hit).count
                if let index = found.firstIndex(where: { $0.to == step.to }) {
                    let old = found[index].steps
                    if (hits, route.count) < (old.dropLast().filter(\.hit).count, old.count) { found[index].steps = route }
                } else {
                    found.append((step.to, route))
                }
                if step.to != Step.off {
                    var next = turn
                    next.apply(step)
                    explore(next, step.to, route)
                }
            }
        }
        explore(self, from, [])
        return found
    }
}
