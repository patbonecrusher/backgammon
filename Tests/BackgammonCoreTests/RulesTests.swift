import XCTest
@testable import BackgammonCore

final class RulesTests: XCTestCase {
    /// A position from lists of (lane, count); lane 24 is the bar. Checkers not placed are borne off.
    func board(white: [(Int, Int)], black: [(Int, Int)]) -> Board {
        var board = Board()
        for (side, placed) in [(Side.white, white), (Side.black, black)] {
            for (lane, count) in placed { board[side, lane] = count }
            board[side, Board.offLane] = 15 - placed.reduce(0) { $0 + $1.1 }
        }
        return board
    }

    func testStartPosition() {
        XCTAssertEqual(Board.start.pips(.white), 167)
        XCTAssertEqual(Board.start.pips(.black), 167)
        XCTAssertFalse(Board.start.isRace)
        XCTAssertNil(Board.start.winner)
    }

    func testOpeningPlaysAreDistinctAndKeepFifteenCheckers() {
        for d1 in 1...6 {
            for d2 in 1...6 {
                let plays = Board.start.plays(.white, d1, d2)
                XCTAssertEqual(Set(plays.map(\.board)).count, plays.count)
                for play in plays {
                    XCTAssertEqual(play.count, d1 == d2 ? 4 : 2)
                    var replay = Board.start
                    for step in play.steps { XCTAssertNotNil(replay.step(.white, from: step.from, die: step.die)); replay.apply(step, .white) }
                    XCTAssertEqual(replay, play.board)
                    XCTAssertEqual((0..<26).reduce(0) { $0 + play.board[.white, $1] }, 15)
                }
            }
        }
        // 6-5 from the start: the back checkers cannot land on the opponent's bar point with the 5 first, etc.
        XCTAssertTrue(Board.start.plays(.white, 6, 5).contains { $0.steps.map(\.from) == [23, 17] })
    }

    func testMustEnterFromTheBar() {
        // White has a checker on the bar; Black holds its 6, 5 and 4 points (White's lanes 18, 19, 20).
        let b = board(white: [(24, 1), (5, 14)], black: [(5, 2), (4, 2), (3, 2), (12, 9)])
        XCTAssertEqual(b.plays(.white, 6, 5)[0].count, 0, "both entry points are blocked")
        let plays = b.plays(.white, 6, 2)
        XCTAssertTrue(plays.allSatisfy { $0.steps[0].from == Board.bar && $0.steps[0].die == 2 })
    }

    func testHitSendsCheckerToBar() {
        let b = board(white: [(12, 2), (5, 13)], black: [(23 - 9, 1), (5, 14)])
        let play = b.plays(.white, 3, 1).first { $0.steps.contains { $0.hit } }!
        XCTAssertEqual(play.board.bar(.black), 1)
        XCTAssertEqual(play.board[.black, 23 - 9], 0)
    }

    func testMustPlayBothDiceWhenPossible() {
        // White: one checker on lane 10, one on lane 6. Black blocks so that 6 then 1 only works one way.
        let b = board(white: [(10, 1), (7, 1), (0, 13)], black: [(23 - 4, 2), (23 - 3, 2), (23 - 1, 2), (0, 9)])
        // Rolling 6-1: 10→4 is blocked, 7→1 is blocked. 1s: 10→9, 7→6. After 10→9, 6 from 9→3 blocked; after 7→6, 6→0 open.
        let plays = b.plays(.white, 6, 1)
        XCTAssertTrue(plays.allSatisfy { $0.count == 2 })
        XCTAssertTrue(plays.allSatisfy { $0.steps.contains { $0.from == 7 && $0.die == 1 } })
        let turn = Turn(board: b, side: .white, dice: 6, 1)
        XCTAssertEqual(turn.legalSteps().map(\.from), [7], "the 1 that leaves the 6 unplayable is not allowed")
    }

    func testMustPlayLargerDieWhenOnlyOneCanBePlayed() {
        // One white checker on lane 9. A 5 lands on 4 (open), a 3 lands on 6 (open); after either, the other is blocked.
        let b = board(white: [(9, 1), (0, 14)], black: [(23 - 1, 2), (0, 13)])
        let plays = b.plays(.white, 5, 3)
        XCTAssertEqual(plays.count, 1)
        XCTAssertEqual(plays[0].steps.map(\.die), [5])
        XCTAssertEqual(Turn(board: b, side: .white, dice: 3, 5).legalSteps().map(\.die), [5])
    }

    func testBearingOff() {
        let b = board(white: [(3, 2), (1, 1)], black: [(23, 15)])
        // A 6 may bear off from the highest point; a 3 cannot bear off from lane 1 while a checker sits on lane 3.
        XCTAssertEqual(b.step(.white, from: 3, die: 6)?.to, Step.off)
        XCTAssertNil(b.step(.white, from: 1, die: 6))
        XCTAssertEqual(b.step(.white, from: 1, die: 2)?.to, Step.off)
        // Not while a checker is outside the home board.
        let outside = board(white: [(6, 1), (3, 1)], black: [(23, 15)])
        XCTAssertNil(outside.step(.white, from: 3, die: 4))
        let doubles = b.plays(.white, 4, 4)
        XCTAssertTrue(doubles.contains { $0.board.winner == .white })
    }

    func testTurnUndoAndRoutes() {
        var turn = Turn(board: .start, side: .white, dice: 3, 1)
        let routes = turn.routes(from: 7)
        XCTAssertEqual(Set(routes.map(\.to)), [6, 4, 3])
        let first = turn.legalSteps().first { $0.from == 7 && $0.die == 3 }!
        turn.apply(first)
        XCTAssertEqual(turn.remaining, [1])
        turn.undo()
        XCTAssertEqual(turn.board, .start)
        XCTAssertEqual(turn.remaining, [3, 1])
        XCTAssertEqual(Turn(board: .start, side: .white, dice: 2, 2).routes(from: 12).map(\.to).sorted(), [4, 6, 8, 10])
    }

    /// A 6-3 where only one checker can play both numbers; the others that could play the 3 are held back.
    func testWithheldLanes() {
        let position = board(white: [(10, 1), (6, 2), (5, 5), (3, 2), (2, 1), (1, 4)], black: [(19, 2), (23, 2), (5, 11)])
        var turn = Turn(board: position, side: .white, dice: 3, 6)
        XCTAssertEqual(turn.owed, 2)
        XCTAssertEqual(Set(turn.legalSteps().map(\.from)), [10])
        XCTAssertEqual(turn.withheldLanes, [6, 5])
        turn.apply(turn.legalSteps()[0])
        XCTAssertEqual(turn.withheldLanes, [])
        XCTAssertEqual(Turn(board: .start, side: .white, dice: 3, 1).withheldLanes, [])
    }

    func testTurnAgreesWithPlays() {
        var rng = SystemRandomNumberGenerator()
        for _ in 0..<300 {
            var board = Board.start
            var side = Side.white
            for _ in 0..<60 where board.winner == nil {
                let d1 = Int.random(in: 1...6, using: &rng), d2 = Int.random(in: 1...6, using: &rng)
                let plays = board.plays(side, d1, d2)
                // Walking random legal steps always ends on one of the positions `plays` lists.
                var turn = Turn(board: board, side: side, dice: d1, d2)
                while let step = turn.legalSteps().randomElement(using: &rng) { turn.apply(step) }
                XCTAssertEqual(turn.steps.count, plays[0].count)
                XCTAssertTrue(plays.contains { $0.board == turn.board })
                board = plays.randomElement(using: &rng)!.board
                side = side.opponent
            }
        }
    }

    func testWinKinds() {
        XCTAssertEqual(Match.winKind(board(white: [], black: [(3, 14)]), winner: .white), .single)
        XCTAssertEqual(Match.winKind(board(white: [], black: [(3, 15)]), winner: .white), .gammon)
        XCTAssertEqual(Match.winKind(board(white: [], black: [(3, 14), (20, 1)]), winner: .white), .backgammon)
        XCTAssertEqual(Match.winKind(board(white: [], black: [(3, 14), (24, 1)]), winner: .white), .backgammon)
    }

    func testMatchScoringAndCrawford() {
        var rng = SystemRandomNumberGenerator()
        var match = Match(length: 3, cubeEnabled: true)
        match.rollOpening(using: &rng)
        guard case .moving(let first, _, _) = match.phase else { return XCTFail() }
        match.play([])
        XCTAssertTrue(match.canDouble(first.opponent))
        match.offerDouble()
        match.answerDouble(take: true)
        XCTAssertEqual(match.cube, Cube(value: 2, owner: first))
        XCTAssertFalse(match.canDouble(first.opponent), "the side that doubled no longer owns the cube")
        match.roll(using: &rng)
        match.play([])
        XCTAssertTrue(match.canDouble(first))
        match.offerDouble()
        match.answerDouble(take: false)
        XCTAssertEqual(match.score(first), 2)
        XCTAssertNil(match.winner)
        match.startNextGame()
        XCTAssertTrue(match.isCrawford)
        match.rollOpening(using: &rng)
        match.play([])
        if case .rollOrDouble(let side) = match.phase { XCTAssertFalse(match.canDouble(side)) }
        match.resign(first, as: .gammon)
        XCTAssertEqual(match.score(first.opponent), 2, "a conceded gammon scores double")
        match.startNextGame()
        XCTAssertFalse(match.isCrawford)
        XCTAssertTrue(match.isPostCrawford)
    }

    func testBotPlaysLegalMovesAtEveryLevel() {
        var rng = SystemRandomNumberGenerator()
        for level in [Level.beginner, .intermediate, .advanced] {
            let bot = Bot(level: level)
            var match = Match(length: 3, cubeEnabled: true)
            match.rollOpening(using: &rng)
            var turns = 0
            // The lookahead levels are slow in a debug build, so they play fewer turns.
            while match.winner == nil && turns < (level == .advanced ? 30 : 150) {
                turns += 1
                switch match.phase {
                case .opening: match.rollOpening(using: &rng)
                case .rollOrDouble(let side):
                    let advice = bot.cubeAdvice(match.board, onRoll: side, cubeCentered: match.cube.owner == nil, context: MatchContext(match, for: side), using: &rng)
                    if match.canDouble(side) && advice.double { match.offerDouble() } else { match.roll(using: &rng) }
                case .doubleOffered(let side):
                    let advice = bot.cubeAdvice(match.board, onRoll: side, cubeCentered: match.cube.owner == nil, context: MatchContext(match, for: side), using: &rng)
                    match.answerDouble(take: advice.take)
                case .moving(let side, let d1, let d2):
                    let play = bot.choosePlay(match.board, side, dice: (d1, d2), context: MatchContext(match, for: side), using: &rng)
                    XCTAssertTrue(match.board.plays(side, d1, d2).contains { $0.board == play.board })
                    match.play(play.steps)
                case .gameOver: match.startNextGame()
                }
            }
        }
    }

    func testCubeDecisions() {
        var rng = SystemRandomNumberGenerator()
        let bot = Bot(level: .intermediate)
        let even = MatchContext(myAway: 7, oppAway: 7, cube: 1, crawfordStarted: false)

        let opening = bot.cubeAdvice(.start, onRoll: .white, cubeCentered: true, context: even, using: &rng)
        XCTAssertFalse(opening.double, "nobody doubles the starting position")
        XCTAssertTrue(opening.take)

        // White needs one roll; Black has hardly started bearing in.
        let won = board(white: [(0, 2)], black: [(12, 5), (7, 5), (5, 5)])
        let cash = bot.cubeAdvice(won, onRoll: .white, cubeCentered: true, context: even, using: &rng)
        XCTAssertFalse(cash.take, "a lost race is a pass")

        // Being on roll is worth something in an even race.
        let ahead = board(white: [(5, 5), (4, 4), (3, 3), (2, 3)], black: [(5, 5), (4, 4), (3, 3), (2, 3)])
        XCTAssertTrue(bot.evaluate(ahead, onRoll: .white).win > 0.55, "the side on roll leads an even race")

        // The cube is dead for a side that already has enough to win.
        let matchPoint = MatchContext(myAway: 1, oppAway: 4, cube: 1, crawfordStarted: true)
        XCTAssertFalse(bot.cubeAdvice(won, onRoll: .white, cubeCentered: true, context: matchPoint, using: &rng).double)

        // After the Crawford game the trailer doubles at once.
        let trailing = MatchContext(myAway: 4, oppAway: 1, cube: 1, crawfordStarted: true)
        XCTAssertTrue(bot.cubeAdvice(.start, onRoll: .white, cubeCentered: true, context: trailing, using: &rng).double)
    }

    func testBotTakesTheWin() {
        var rng = SystemRandomNumberGenerator()
        let last = board(white: [(3, 1), (1, 1)], black: [(5, 3)])
        for level in Level.allCases {
            let play = Bot(level: level).choosePlay(last, .white, dice: (4, 2), context: MatchContext(myAway: 3, oppAway: 3, cube: 1, crawfordStarted: false), using: &rng)
            XCTAssertEqual(play.board.winner, .white, "\(level.name) bears off both checkers")
        }
    }
}
