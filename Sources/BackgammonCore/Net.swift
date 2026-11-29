import Foundation

/// What the network thinks of a position, from the seat of one side.
public struct Evaluation: Sendable, Equatable {
    /// Chance of winning the game, including gammons and backgammons.
    public var win: Float
    /// Chance of winning a gammon or better, and of winning a backgammon.
    public var winGammon: Float, winBackgammon: Float
    public var loseGammon: Float, loseBackgammon: Float

    public init(win: Float, winGammon: Float, winBackgammon: Float, loseGammon: Float, loseBackgammon: Float) {
        self.win = min(max(win, 0), 1)
        self.winGammon = min(max(winGammon, 0), self.win)
        self.winBackgammon = min(max(winBackgammon, 0), self.winGammon)
        self.loseGammon = min(max(loseGammon, 0), 1 - self.win)
        self.loseBackgammon = min(max(loseBackgammon, 0), self.loseGammon)
    }

    /// The same position seen from the other seat.
    public var flipped: Evaluation {
        Evaluation(win: 1 - win, winGammon: loseGammon, winBackgammon: loseBackgammon, loseGammon: winGammon, loseBackgammon: winBackgammon)
    }

    /// Expected points per game with no cube: +1 a win, +2 a gammon, +3 a backgammon.
    public var equity: Float { 2 * win - 1 + winGammon + winBackgammon - loseGammon - loseBackgammon }

    static func + (a: Evaluation, b: Evaluation) -> Evaluation {
        Evaluation(win: a.win + b.win, winGammon: a.winGammon + b.winGammon, winBackgammon: a.winBackgammon + b.winBackgammon,
                   loseGammon: a.loseGammon + b.loseGammon, loseBackgammon: a.loseBackgammon + b.loseBackgammon)
    }

    func scaled(_ k: Float) -> Evaluation {
        Evaluation(win: win * k, winGammon: winGammon * k, winBackgammon: winBackgammon * k, loseGammon: loseGammon * k, loseBackgammon: loseBackgammon * k)
    }
}

/// A small feed-forward network that scores positions. It was trained by playing against itself
/// (temporal-difference learning, as in TD-Gammon); see Tools/Train.
public final class Net: @unchecked Sendable {
    public static let inputs = 199
    public static let outputs = 5
    public let hidden: Int

    // w1 is one row of `hidden` weights per input; w2 one row per output.
    let w1: UnsafeMutablePointer<Float>, b1: UnsafeMutablePointer<Float>
    let w2: UnsafeMutablePointer<Float>, b2: UnsafeMutablePointer<Float>
    private var count: Int { Net.inputs * hidden + hidden + Net.outputs * hidden + Net.outputs }

    /// A network with small random weights, ready to be trained.
    public init(hidden: Int, seed: UInt64 = 1) {
        self.hidden = hidden
        w1 = .allocate(capacity: Net.inputs * hidden); b1 = .allocate(capacity: hidden)
        w2 = .allocate(capacity: Net.outputs * hidden); b2 = .allocate(capacity: Net.outputs)
        var state = seed
        func small() -> Float {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return (Float(state >> 40) / Float(1 << 24) - 0.5) * 0.2
        }
        for i in 0..<Net.inputs * hidden { w1[i] = small() }
        for i in 0..<hidden { b1[i] = 0 }
        for i in 0..<Net.outputs * hidden { w2[i] = small() }
        for i in 0..<Net.outputs { b2[i] = 0 }
    }

    public convenience init(data: Data) throws {
        struct BadFile: Error {}
        guard data.count >= 12 else { throw BadFile() }
        let header = data.withUnsafeBytes { [$0.loadUnaligned(fromByteOffset: 0, as: UInt32.self), $0.loadUnaligned(fromByteOffset: 4, as: UInt32.self), $0.loadUnaligned(fromByteOffset: 8, as: UInt32.self)] }
        guard header[0] == 0x4E_47_42_31, Int(header[1]) == Net.inputs, 1...4096 ~= Int(header[2]) else { throw BadFile() }
        self.init(hidden: Int(header[2]))
        guard data.count == 12 + count * 4 else { throw BadFile() }
        data.withUnsafeBytes { raw in
            var offset = 12
            for (pointer, n) in [(w1, Net.inputs * hidden), (b1, hidden), (w2, Net.outputs * hidden), (b2, Net.outputs)] {
                for i in 0..<n { pointer[i] = raw.loadUnaligned(fromByteOffset: offset + i * 4, as: Float.self) }
                offset += n * 4
            }
        }
    }

    /// The network that ships with the app.
    public static let bundled: Net = {
        guard let url = Bundle.module.url(forResource: "net", withExtension: "bin"), let data = try? Data(contentsOf: url), let net = try? Net(data: data) else {
            return Net(hidden: 8)
        }
        return net
    }()

    deinit { w1.deallocate(); b1.deallocate(); w2.deallocate(); b2.deallocate() }

    public var data: Data {
        var data = Data()
        for value in [UInt32(0x4E_47_42_31), UInt32(Net.inputs), UInt32(hidden)] { withUnsafeBytes(of: value) { data.append(contentsOf: $0) } }
        for (pointer, n) in [(w1, Net.inputs * hidden), (b1, hidden), (w2, Net.outputs * hidden), (b2, Net.outputs)] {
            data.append(UnsafeBufferPointer(start: pointer, count: n))
        }
        return data
    }

    /// Writes the non-zero inputs for a position with `side` on roll. Returns how many there are (at most 64).
    @inline(__always)
    private func encode(_ board: Board, _ side: Side, _ index: UnsafeMutablePointer<Int32>, _ value: UnsafeMutablePointer<Float>) -> Int {
        var n = 0
        @inline(__always) func put(_ i: Int, _ v: Float) { index[n] = Int32(i); value[n] = v; n += 1 }
        var base = 0
        for seat in 0..<2 {
            let who = seat == 0 ? side : side.opponent
            for lane in 0..<24 {
                let c = board[who, lane]
                if c == 0 { continue }
                let i = base + lane * 4
                put(i, 1)
                if c >= 2 { put(i + 1, 1) }
                if c >= 3 { put(i + 2, 1) }
                if c >= 4 { put(i + 3, Float(c - 3) / 2) }
            }
            if board.bar(who) > 0 { put(base + 96, Float(board.bar(who)) / 2) }
            if board.off(who) > 0 { put(base + 97, Float(board.off(who)) / 15) }
            base += 98
        }
        put(196, Float(board.pips(side)) / 167)
        put(197, Float(board.pips(side.opponent)) / 167)
        if board.isRace { put(198, 1) }
        return n
    }

    @inline(__always)
    private func forward(_ index: UnsafeMutablePointer<Int32>, _ value: UnsafeMutablePointer<Float>, _ n: Int,
                         _ h: UnsafeMutablePointer<Float>, _ out: UnsafeMutablePointer<Float>) {
        let hidden = self.hidden
        for j in 0..<hidden { h[j] = b1[j] }
        for k in 0..<n {
            let row = w1 + Int(index[k]) * hidden, v = value[k]
            for j in 0..<hidden { h[j] += row[j] * v }
        }
        for j in 0..<hidden { h[j] = 1 / (1 + expf(-h[j])) }
        for o in 0..<Net.outputs {
            let row = w2 + o * hidden
            var sum = b2[o]
            for j in 0..<hidden { sum += row[j] * h[j] }
            out[o] = 1 / (1 + expf(-sum))
        }
    }

    /// Scores a position from the seat of `side`, who is about to roll. Finished games are scored exactly.
    public func evaluate(_ board: Board, onRoll side: Side) -> Evaluation {
        if let winner = board.winner {
            let kind = Match.winKind(board, winner: winner).rawValue
            let result = Evaluation(win: 1, winGammon: kind >= 2 ? 1 : 0, winBackgammon: kind >= 3 ? 1 : 0, loseGammon: 0, loseBackgammon: 0)
            return winner == side ? result : result.flipped
        }
        return withUnsafeTemporaryAllocation(of: Float.self, capacity: hidden + 64 + Net.outputs) { scratch in
            withUnsafeTemporaryAllocation(of: Int32.self, capacity: 64) { index in
                let h = scratch.baseAddress!, value = h + hidden, out = value + 64
                let n = encode(board, side, index.baseAddress!, value)
                forward(index.baseAddress!, value, n, h, out)
                // A side that has borne a checker off cannot lose a gammon.
                return Evaluation(win: out[0],
                                  winGammon: board.off(side.opponent) > 0 ? 0 : out[1], winBackgammon: board.off(side.opponent) > 0 ? 0 : out[2],
                                  loseGammon: board.off(side) > 0 ? 0 : out[3], loseBackgammon: board.off(side) > 0 ? 0 : out[4])
            }
        }
    }

    /// One training step: nudges the network's answer for this position towards `target`
    /// (win, win gammon, win backgammon, lose gammon, lose backgammon). Safe to call from several threads at once
    /// in the lock-free "Hogwild" sense: updates may interleave, which is harmless for this kind of training.
    public func train(_ board: Board, onRoll side: Side, target: Evaluation, rate: Float) {
        withUnsafeTemporaryAllocation(of: Float.self, capacity: 2 * hidden + 64 + 2 * Net.outputs) { scratch in
            withUnsafeTemporaryAllocation(of: Int32.self, capacity: 64) { index in
                let hidden = self.hidden
                let h = scratch.baseAddress!, value = h + hidden, out = value + 64, delta = out + Net.outputs, back = delta + Net.outputs
                let n = encode(board, side, index.baseAddress!, value)
                forward(index.baseAddress!, value, n, h, out)
                let goal = [target.win, target.winGammon, target.winBackgammon, target.loseGammon, target.loseBackgammon]
                for j in 0..<hidden { back[j] = 0 }
                for o in 0..<Net.outputs {
                    let d = (goal[o] - out[o]) * out[o] * (1 - out[o])
                    let row = w2 + o * hidden
                    for j in 0..<hidden { back[j] += d * row[j]; row[j] += rate * d * h[j] }
                    b2[o] += rate * d
                }
                for j in 0..<hidden { back[j] *= h[j] * (1 - h[j]) * rate; b1[j] += back[j] }
                for k in 0..<n {
                    let row = w1 + Int(index.baseAddress![k]) * hidden, v = value[k]
                    for j in 0..<hidden { row[j] += back[j] * v }
                }
            }
        }
    }
}
