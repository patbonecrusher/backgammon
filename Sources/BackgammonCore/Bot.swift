import Foundation

public enum Level: Int, Codable, Sendable, CaseIterable, Identifiable {
    case beginner, casual, intermediate, advanced, expert

    public var id: Int { rawValue }

    public var name: String {
        switch self {
        case .beginner: "Beginner"
        case .casual: "Casual"
        case .intermediate: "Intermediate"
        case .advanced: "Advanced"
        case .expert: "Expert"
        }
    }

    public var blurb: String {
        switch self {
        case .beginner: "Knows the rules, makes plenty of mistakes."
        case .casual: "Plays sensibly but slips now and then."
        case .intermediate: "Solid positional play, no lookahead."
        case .advanced: "Looks one roll ahead before moving."
        case .expert: "Looks two rolls ahead and handles the cube carefully."
        }
    }

    /// Random error added to each candidate's score, in points per game. This is what makes the easy levels easy.
    var noise: Float { self == .beginner ? 0.22 : self == .casual ? 0.10 : 0 }
    /// How many rolls ahead the best candidates are checked.
    var depth: Int { self == .expert ? 2 : self == .advanced ? 1 : 0 }
    /// How far short of the point where the opponent should give up this level is willing to double.
    /// A strong player doubles a little before that point, so as not to lose the chance; weaker players wait
    /// until they are clearly winning, which is also less tiresome to play against.
    var doublingWindow: Float {
        switch self {
        case .beginner: 0
        case .casual: 0.02
        case .intermediate: 0.04
        case .advanced, .expert: 0.05
        }
    }
    /// The share of games in which this level is willing to double at all. Doubling every time it gets ahead is
    /// sound play, but it is relentless to play against, so the easier levels leave the cube alone in most games.
    var cubeUse: Float {
        switch self {
        case .beginner: 0.2
        case .casual: 0.4
        case .intermediate: 0.7
        case .advanced, .expert: 1
        }
    }
}

/// The match situation a decision is made in, from the seat of the side deciding.
public struct MatchContext: Sendable {
    public var myAway: Int, oppAway: Int
    public var cube: Int
    /// True once the Crawford game has started, so later games are post-Crawford.
    public var crawfordStarted: Bool
    /// The game's `Match.cubeMood`. At 0 every level is willing to double.
    public var cubeMood: Float = 0

    public init(myAway: Int, oppAway: Int, cube: Int, crawfordStarted: Bool) {
        self.myAway = myAway; self.oppAway = oppAway; self.cube = cube; self.crawfordStarted = crawfordStarted
    }

    public init(_ match: Match, for side: Side) {
        self.init(myAway: match.away(side), oppAway: match.away(side.opponent), cube: match.cube.value,
                  crawfordStarted: match.isCrawford || match.isPostCrawford)
        cubeMood = match.cubeMood ?? 0
    }

    /// Chance of winning the match when I need `mine` more points and the opponent `theirs`.
    func matchChance(_ mine: Int, _ theirs: Int) -> Float {
        if mine <= 0 { return 1 }
        if theirs <= 0 { return 0 }
        if mine == 1 || theirs == 1 {
            let trailer = max(mine, theirs)
            var leader: Float
            if trailer == 1 {
                leader = 0.5
            } else if crawfordStarted {
                // After the Crawford game the trailer doubles at once, so it needs about half as many wins.
                leader = 1 - powf(0.5, Float((trailer + 1) / 2))
            } else {
                // The Crawford game is next (Woolsey's table).
                let table: [Float] = [0.5, 0.5, 0.70, 0.75, 0.83, 0.85, 0.90, 0.91, 0.94, 0.95, 0.96, 0.97, 0.975, 0.98, 0.985, 0.99]
                leader = table[min(trailer, table.count - 1)]
            }
            return mine == 1 ? leader : 1 - leader
        }
        // Janowski's formula, close to the published tables when both sides are two or more away.
        return 0.5 + 0.85 * Float(theirs - mine) / Float(max(mine, theirs) + 6)
    }

    /// Match-winning chances after each way the game can end with the cube at `cube`:
    /// win 1x, 2x, 3x, then lose 1x, 2x, 3x.
    func outcomes(cube: Int) -> Outcomes {
        Outcomes(win: (1...3).map { matchChance(myAway - $0 * cube, oppAway) }, lose: (1...3).map { matchChance(myAway, oppAway - $0 * cube) })
    }

    struct Outcomes {
        var win: [Float], lose: [Float]

        /// Chance of winning the match from a position, treating the cube as fixed.
        func value(_ e: Evaluation) -> Float {
            (e.win - e.winGammon) * win[0] + (e.winGammon - e.winBackgammon) * win[1] + e.winBackgammon * win[2]
                + (1 - e.win - e.loseGammon) * lose[0] + (e.loseGammon - e.loseBackgammon) * lose[1] + e.loseBackgammon * lose[2]
        }
    }
}

/// The computer opponent.
public struct Bot: Sendable {
    public let level: Level
    let net: Net

    public init(level: Level, net: Net = .bundled) {
        self.level = level
        self.net = net
    }

    // MARK: Moving

    /// Chooses how to play a roll.
    public func choosePlay<G: RandomNumberGenerator>(_ board: Board, _ side: Side, dice: (Int, Int), context: MatchContext, using rng: inout G) -> Play {
        let plays = board.plays(side, dice.0, dice.1)
        guard plays.count > 1 else { return plays[0] }
        // No level misses a play that wins on the spot.
        if let winning = plays.first(where: { $0.board.winner == side }) { return winning }
        let outcomes = context.outcomes(cube: context.cube)

        if level.noise > 0 {
            // The easy levels judge by points per game and misjudge each candidate by a random amount.
            var best = plays[0]
            var bestScore = -Float.infinity
            for play in plays {
                // Much less error once the game is a plain race: even a beginner knows to bring checkers home and off.
                let noise = level.noise * (play.board.isRace ? 0.2 : 1)
                let score = net.evaluate(play.board, onRoll: side.opponent).flipped.equity + noise * Float.gaussian(using: &rng)
                if score > bestScore { bestScore = score; best = play }
            }
            return best
        }

        var ranked = plays.map { (play: $0, score: value($0.board, onRoll: side.opponent, depth: 0, for: side, outcomes)) }
        ranked.sort { $0.score > $1.score }
        if level.depth >= 1 {
            ranked = Array(ranked.prefix(8)).map { ($0.play, value($0.play.board, onRoll: side.opponent, depth: 1, for: side, outcomes)) }
            ranked.sort { $0.score > $1.score }
        }
        if level.depth >= 2 {
            ranked = Array(ranked.prefix(3)).map { ($0.play, value($0.play.board, onRoll: side.opponent, depth: 2, for: side, outcomes)) }
            ranked.sort { $0.score > $1.score }
        }
        return ranked[0].play
    }

    /// My chance of winning the match from `board` with `mover` about to roll, looking `depth` rolls ahead.
    /// Both sides are assumed to pick the play the network likes best.
    private func value(_ board: Board, onRoll mover: Side, depth: Int, for me: Side, _ outcomes: MatchContext.Outcomes) -> Float {
        func now(_ board: Board, _ mover: Side) -> Float {
            let e = net.evaluate(board, onRoll: mover)
            return outcomes.value(mover == me ? e : e.flipped)
        }
        if depth == 0 || board.winner != nil { return now(board, mover) }
        var total: Float = 0
        for d1 in 1...6 {
            for d2 in d1...6 {
                var best: Board?
                var bestScore = -Float.infinity
                for play in board.plays(mover, d1, d2) {
                    let mine = now(play.board, mover.opponent)
                    let score = mover == me ? mine : -mine
                    if score > bestScore { bestScore = score; best = play.board }
                }
                let reached = depth == 1 ? (mover == me ? bestScore : -bestScore) : value(best!, onRoll: mover.opponent, depth: depth - 1, for: me, outcomes)
                total += reached * (d1 == d2 ? 1 : 2)
            }
        }
        return total / 36
    }

    /// The position as the side about to roll sees it, averaged over that side's 21 rolls. This is steadier than
    /// asking the network once, which matters for the cube: one over-optimistic reading there costs a whole game.
    public func evaluate(_ board: Board, onRoll side: Side) -> Evaluation {
        guard board.winner == nil else { return net.evaluate(board, onRoll: side) }
        var total = Evaluation(win: 0, winGammon: 0, winBackgammon: 0, loseGammon: 0, loseBackgammon: 0)
        var sums = [Float](repeating: 0, count: 5)
        for d1 in 1...6 {
            for d2 in d1...6 {
                var best = total
                var bestEquity = -Float.infinity
                for play in board.plays(side, d1, d2) {
                    let e = net.evaluate(play.board, onRoll: side.opponent).flipped
                    if e.equity > bestEquity { bestEquity = e.equity; best = e }
                }
                let weight: Float = d1 == d2 ? 1 : 2
                sums[0] += best.win * weight; sums[1] += best.winGammon * weight; sums[2] += best.winBackgammon * weight
                sums[3] += best.loseGammon * weight; sums[4] += best.loseBackgammon * weight
            }
        }
        total = Evaluation(win: sums[0] / 36, winGammon: sums[1] / 36, winBackgammon: sums[2] / 36, loseGammon: sums[3] / 36, loseBackgammon: sums[4] / 36)
        return total
    }

    // MARK: The cube

    public struct CubeAdvice: Sendable {
        public var double: Bool
        public var take: Bool
    }

    /// Whether the side on roll should double, and whether the other side should take if it does.
    /// `context` is from the seat of the side on roll, with the cube at its current value.
    public func cubeAdvice<G: RandomNumberGenerator>(_ board: Board, onRoll side: Side, cubeCentered: Bool, context: MatchContext, using rng: inout G) -> CubeAdvice {
        let e = evaluate(board, onRoll: side)
        let cube = context.cube
        let now = context.outcomes(cube: cube), doubled = context.outcomes(cube: cube * 2)
        let noDouble = now.value(e)
        let pass = context.matchChance(context.myAway - cube, context.oppAway)

        // With the cube doubled, the average result when I win and when I lose.
        let w = max(e.win, 0.0001), l = max(1 - e.win, 0.0001)
        let whenWin = ((e.win - e.winGammon) * doubled.win[0] + (e.winGammon - e.winBackgammon) * doubled.win[1] + e.winBackgammon * doubled.win[2]) / w
        let whenLose = ((1 - e.win - e.loseGammon) * doubled.lose[0] + (e.loseGammon - e.loseBackgammon) * doubled.lose[1] + e.loseBackgammon * doubled.lose[2]) / l
        // The winning chance above which the opponent does better to give up the game.
        var cashPoint: Float = whenWin - whenLose > 0.0001 ? (pass - whenLose) / (whenWin - whenLose) : 1
        // Owning a cube it can still use is worth a little to the taker.
        if context.oppAway > cube * 2 { cashPoint += 0.03 }
        cashPoint = min(max(cashPoint, 0), 1)
        // The easy levels misjudge how far behind they are when deciding whether to take.
        let take = e.win + level.noise * 0.5 * Float.gaussian(using: &rng) < cashPoint
        // The easier levels leave the cube alone altogether in most games.
        if context.cubeMood >= level.cubeUse { return CubeAdvice(double: false, take: take) }

        // After the Crawford game the trailer has nothing to lose by doubling straight away.
        if context.crawfordStarted && context.oppAway == 1 && context.myAway > 1 { return CubeAdvice(double: true, take: take) }

        // The decision to double uses no random error: with a fresh error every turn, a weak level would sooner or
        // later imagine a big lead and double from nowhere. The network is also a little hopeful about the side on
        // roll, so its estimate is trimmed first.
        let win = e.win - 0.02
        var double: Bool
        if win < cashPoint {
            // Double when a good roll or two would lose the market, and the doubled game is worth more.
            let window = level.doublingWindow * (cubeCentered ? 1 : 0.7)
            double = win >= cashPoint - window && win * whenWin + (1 - win) * whenLose > noDouble
        } else {
            // The opponent should pass. Play on only when the gammons make that worth more than cashing.
            double = noDouble <= pass
        }
        if cube >= context.myAway { double = false }
        return CubeAdvice(double: double, take: take)
    }
}

extension Bot {
    /// What giving up now should cost: a single game unless a gammon or backgammon is still a real possibility.
    public func fairResignation(_ board: Board, resigning side: Side, onRoll: Side) -> WinKind {
        let e = net.evaluate(board, onRoll: onRoll)
        let mine = onRoll == side ? e : e.flipped
        let most = Match.winKind(board, winner: side.opponent)
        return min(most, mine.loseBackgammon > 0.03 ? .backgammon : mine.loseGammon > 0.03 ? .gammon : .single)
    }
}

extension Float {
    /// A normally distributed number with mean 0 and standard deviation 1.
    static func gaussian<G: RandomNumberGenerator>(using rng: inout G) -> Float {
        let u = Float.random(in: Float.leastNonzeroMagnitude...1, using: &rng), v = Float.random(in: 0..<1, using: &rng)
        return (-2 * logf(u)).squareRoot() * cosf(2 * .pi * v)
    }
}
