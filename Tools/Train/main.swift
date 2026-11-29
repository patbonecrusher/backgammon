// Trains the bot's network by self-play (TD learning) and writes it to a file.
//
//   swift run -c release -Xswiftc -Ounchecked Train --games 2000000 --hidden 80 --out Sources/BackgammonCore/Resources/net.bin
//
// Options: --threads N (default: all cores), --resume file, --rate 0.1 --final-rate 0.02, --report seconds.
//
//   swift run -c release -Xswiftc -Ounchecked Train --duel Sources/BackgammonCore/Resources/net.bin --games 2000
//
// plays each level of the bot against the one below it and prints the average points per game.
import BackgammonCore
import Foundation

struct SplitMix: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

var options: [String: String] = [:]
var arguments = Array(CommandLine.arguments.dropFirst())
while arguments.count >= 2 { options[arguments[0]] = arguments[1]; arguments.removeFirst(2) }
let games = Int(options["--games"] ?? "") ?? 200_000
let hidden = Int(options["--hidden"] ?? "") ?? 80
let threads = Int(options["--threads"] ?? "") ?? ProcessInfo.processInfo.activeProcessorCount
let startRate = Float(options["--rate"] ?? "") ?? 0.1
let finalRate = Float(options["--final-rate"] ?? "") ?? 0.02
let reportEvery = Double(options["--report"] ?? "") ?? 120
let out = URL(fileURLWithPath: options["--out"] ?? "net.bin")
let net = try options["--resume"].map { try Net(data: Data(contentsOf: URL(fileURLWithPath: $0))) } ?? Net(hidden: hidden, seed: 20261128)

typealias Policy = (Board, Side, Int, Int, inout SplitMix) -> Board

/// Picks the position the network thinks is worst for the opponent.
func greedy(_ net: Net) -> Policy {
    { board, side, d1, d2, _ in
        var best = board, bestEquity = Float.infinity
        for play in board.plays(side, d1, d2) {
            let equity = net.evaluate(play.board, onRoll: side.opponent).equity
            if equity < bestEquity { bestEquity = equity; best = play.board }
        }
        return best
    }
}

/// A hand-written novice to measure against: make points, avoid blots, hit, run.
let novice: Policy = { board, side, d1, d2, _ in
    var best = board, bestScore = -Float.infinity
    for play in board.plays(side, d1, d2) {
        let b = play.board
        var score = Float(b.pips(side.opponent) - b.pips(side)) * 0.03 + Float(b.off(side)) * 1.5 + Float(b.bar(side.opponent)) * 2
        for lane in 0..<24 {
            let count = b[side, lane]
            if count == 1 { score -= 0.6 + Float(lane) * 0.05 } else if count >= 2 { score += lane < 8 ? 1 : 0.5 }
        }
        if score > bestScore { bestScore = score; best = b }
    }
    return best
}

/// Plays one game without a cube. Returns the points White won (negative when Black won).
func playGame(_ white: Policy, _ black: Policy, _ rng: inout SplitMix) -> Int {
    var board = Board.start
    var d1 = 0, d2 = 0
    repeat { d1 = Int.random(in: 1...6, using: &rng); d2 = Int.random(in: 1...6, using: &rng) } while d1 == d2
    var side: Side = Bool.random(using: &rng) ? .white : .black
    while true {
        board = (side == .white ? white : black)(board, side, d1, d2, &rng)
        if let winner = board.winner {
            let points = Match.winKind(board, winner: winner).rawValue
            return winner == .white ? points : -points
        }
        side = side.opponent
        d1 = Int.random(in: 1...6, using: &rng); d2 = Int.random(in: 1...6, using: &rng)
    }
}

/// Average points per game for `a` against `b`, over `count` games played on all cores.
func compare(_ a: @escaping Policy, _ b: @escaping Policy, count: Int, seed: UInt64) -> Double {
    let lock = NSLock()
    var total = 0
    DispatchQueue.concurrentPerform(iterations: 16) { chunk in
        var rng = SplitMix(state: seed &+ UInt64(chunk) &* 7919)
        var sum = 0
        for _ in 0..<count / 16 { sum += playGame(a, b, &rng) }
        lock.lock(); total += sum; lock.unlock()
    }
    return Double(total) / Double(count / 16 * 16)
}

func selfPlay(_ rng: inout SplitMix, rate: Float) {
    var board = Board.start
    var d1 = 0, d2 = 0
    repeat { d1 = Int.random(in: 1...6, using: &rng); d2 = Int.random(in: 1...6, using: &rng) } while d1 == d2
    var side = Side.white
    while true {
        var best = board, bestSeen = Evaluation(win: 0, winGammon: 0, winBackgammon: 0, loseGammon: 0, loseBackgammon: 0), bestEquity = Float.infinity
        for play in board.plays(side, d1, d2) {
            let seen = net.evaluate(play.board, onRoll: side.opponent)
            let equity = seen.equity
            if equity < bestEquity { bestEquity = equity; bestSeen = seen; best = play.board }
        }
        // The position before the roll should have predicted the position after it.
        net.train(board, onRoll: side, target: bestSeen.flipped, rate: rate)
        board = best
        if board.winner != nil { return }
        side = side.opponent
        d1 = Int.random(in: 1...6, using: &rng); d2 = Int.random(in: 1...6, using: &rng)
    }
}

func describeOpenings() -> String {
    [(3, 1), (4, 2), (6, 1), (6, 5), (5, 3), (6, 4), (2, 1)].map { d1, d2 in
        var best: Play?, bestEquity = Float.infinity
        for play in Board.start.plays(.white, d1, d2) {
            let equity = net.evaluate(play.board, onRoll: .black).equity
            if equity < bestEquity { bestEquity = equity; best = play }
        }
        return "\(d1)\(d2): " + best!.steps.map { "\($0.from + 1)/\($0.to + 1)" }.joined(separator: " ")
    }.joined(separator: "   ")
}

/// A level of the bot as a policy, playing money-style games (a long match at 0-0).
func bot(_ level: Level, _ net: Net) -> Policy {
    let bot = Bot(level: level, net: net)
    let context = MatchContext(myAway: 25, oppAway: 25, cube: 1, crawfordStarted: false)
    return { board, side, d1, d2, rng in bot.choosePlay(board, side, dice: (d1, d2), context: context, using: &rng).board }
}

if let path = options["--duel"] {
    let net = try Net(data: Data(contentsOf: URL(fileURLWithPath: path)))
    let count = Int(options["--games"] ?? "") ?? 2000
    print(String(format: "%@ vs novice heuristic: %+.3f ppg", Level.beginner.name, compare(bot(.beginner, net), novice, count: count, seed: 1)))
    for (stronger, weaker) in zip(Level.allCases.dropFirst(), Level.allCases) {
        let games = stronger == .expert ? count / 8 : count
        print(String(format: "%@ vs %@: %+.3f ppg over %d games", stronger.name, weaker.name, compare(bot(stronger, net), bot(weaker, net), count: games, seed: 7), games))
        fflush(stdout)
    }
    exit(0)
}

let lock = NSLock()
var done = 0
let began = Date()
print("training \(games) games, \(net.hidden) hidden units, \(threads) threads")

let trainers = DispatchGroup()
for thread in 0..<threads {
    DispatchQueue.global(qos: .userInitiated).async(group: trainers) {
        var rng = SplitMix(state: UInt64(thread + 1) &* 0x1234_5678_9ABC + UInt64(Date().timeIntervalSince1970))
        while true {
            lock.lock(); let index = done; if done < games { done += 1 }; lock.unlock()
            if index >= games { return }
            let progress = Float(index) / Float(games)
            selfPlay(&rng, rate: startRate * powf(finalRate / startRate, progress))
        }
    }
}

func report() {
    lock.lock(); let count = done; lock.unlock()
    try? net.data.write(to: out, options: .atomic)
    let vsNovice = compare(greedy(net), novice, count: 4000, seed: 99)
    let elapsed = Date().timeIntervalSince(began)
    print(String(format: "%8d games  %5.0fs  %5.0f games/s  vs novice %+.3f ppg   %@", count, elapsed, Double(count) / elapsed, vsNovice, describeOpenings()))
    fflush(stdout)
}

while trainers.wait(timeout: .now() + reportEvery) == .timedOut { report() }
report()
print("wrote \(out.path)")
