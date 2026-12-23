import BackgammonCore
import Observation
import SwiftUI

/// A die as drawn on the board.
struct ShownDie: Identifiable, Equatable {
    let id: Int
    var value: Int
    var side: Side
    var used = false
}

/// A match against the computer as the screen shows it: the rules state plus checkers, dice, selection and timing.
/// The player is always `Side.white`; the computer is `Side.black`.
@MainActor @Observable
final class GameModel {
    nonisolated static let player = Side.white
    nonisolated static let computer = Side.black

    private(set) var match: Match
    let level: Level

    /// The player's turn while it is being played.
    private(set) var turn: Turn?
    private(set) var checkers: [Checker]
    private(set) var dice: [ShownDie] = []
    /// Changes each time dice are thrown, to drive the tumble animation.
    private(set) var rollCount = 0
    /// The lane the player has picked up from, and where that checker can go.
    private(set) var selection: Int?
    private(set) var routes: [(to: Int, steps: [Step])] = []
    /// The checker being dragged and how far.
    var dragOffset = CGSize.zero
    private(set) var draggedID: Int?
    private(set) var lastMovedID: Int?
    private(set) var message: String?
    private(set) var hint: String?
    private(set) var computerThinking = false
    /// True once the result of a finished game should be on screen.
    private(set) var showingResult = false
    /// Counters that tick when a checker is moved, hit, lands on the bar after being hit, or is borne off.
    /// The screen plays a different haptic for each.
    private(set) var moveCount = 0
    private(set) var hitCount = 0
    private(set) var hitLandedCount = 0
    private(set) var bearOffCount = 0
    private(set) var bearOffLandedCount = 0

    /// One entry per move the player made, however many dice it used: the checkers and the number of steps before it.
    private var noteTask: Task<Void, Never>?
    private var undoStack: [(checkers: [Checker], steps: Int)] = []
    private var isAnimating = false
    private var recordedGames: Int
    private var task: Task<Void, Never>?
    private var rng = SystemRandomNumberGenerator()
    private let bot: Bot
    private let settings: AppSettings
    private let stats: StatsStore
    private let sounds: SoundPlayer
    /// Multiplies every pause. Zero in UI tests and screenshots.
    var pace = 1.0
    /// Lets the computer play the player's side too, to test whole matches without touching the screen.
    var autoplay = false

    init(length: Int, cubeEnabled: Bool, level: Level, settings: AppSettings, stats: StatsStore, sounds: SoundPlayer) {
        match = Match(length: length, cubeEnabled: cubeEnabled)
        self.level = level
        bot = Bot(level: level)
        checkers = Checker.layout(for: .start)
        recordedGames = 0
        self.settings = settings; self.stats = stats; self.sounds = sounds
    }

    // MARK: What the screen asks

    var playerOnRoll: Bool { match.phase == .rollOrDouble(Self.player) && !isBusy }
    var canDouble: Bool { playerOnRoll && match.canDouble(Self.player) }
    var canUndo: Bool { turn?.steps.isEmpty == false && !isAnimating }
    var canFinish: Bool { turn?.steps.isEmpty == false && turn?.isFinished == true && !isAnimating }
    var doubleOfferedToPlayer: Bool { match.phase == .doubleOffered(by: Self.computer) }
    var canResign: Bool { match.phase != .gameOver && match.phase != .opening }
    var canHint: Bool { turn != nil && turn?.isFinished == false && hint == nil }
    private var isBusy: Bool { isAnimating || computerThinking }

    /// The position on screen, including the steps of a turn in progress.
    var board: Board { turn?.board ?? match.board }
    /// Lanes holding a checker the player may move now.
    var movableLanes: Set<Int> { isAnimating ? [] : Set(turn?.legalSteps().map(\.from) ?? []) }
    /// Checkers the dice could move but the rules will not let go: tapping one says why.
    var withheldLanes: Set<Int> { isAnimating ? [] : turn?.withheldLanes ?? [] }

    func pips(_ side: Side) -> Int { board.pips(side) }

    /// What resigning now would cost, in points.
    var resignationCost: Int { resignationKind.rawValue * match.cube.value }

    private var resignationKind: WinKind {
        let onRoll: Side = switch match.phase {
        case .rollOrDouble(let side), .moving(let side, _, _): side
        case .doubleOffered(let side): side
        default: Self.player
        }
        return bot.fairResignation(match.board, resigning: Self.player, onRoll: onRoll)
    }

    // MARK: What the player does

    /// Starts or continues the game: the computer plays until it is the player's turn to act.
    func resume() {
        task?.cancel()
        // A cancelled run never gets to take its own message down ("Computer takes" while the player is already rolling).
        if message != nil { say(nil) }
        // If the computer was interrupted halfway through a move, put the checkers back where the rules say they are.
        if !isAnimating, checkers.map(\.place).sorted() != Checker.layout(for: board).map(\.place).sorted() {
            checkers = Checker.layout(for: board)
        }
        task = Task { [weak self] in try? await self?.run() }
    }

    func stop() {
        task?.cancel()
        save()
    }

    func roll() {
        guard playerOnRoll else { return }
        let dice = match.roll(using: &rng)
        stats.addRoll(dice.0, dice.1, player: true)
        save()
        resume()
    }

    func double() {
        guard canDouble else { return }
        match.offerDouble()
        sounds.play(.cube)
        save()
        resume()
    }

    func answerDouble(take: Bool) {
        guard doubleOfferedToPlayer else { return }
        match.answerDouble(take: take)
        sounds.play(.cube)
        save()
        resume()
    }

    func resign() {
        guard canResign else { return }
        task?.cancel()
        let kind = resignationKind
        if let turn { checkers = Checker.layout(for: turn.start) }
        turn = nil
        clearSelection()
        computerThinking = false
        isAnimating = false
        match.resign(Self.player, as: kind)
        save()
        resume()
    }

    func nextGame() {
        guard match.phase == .gameOver, match.winner == nil else { return }
        match.startNextGame()
        showingResult = false
        dice = []
        withAnimation(.smooth(duration: 0.7)) { checkers = Checker.layout(for: match.board) }
        save()
        resume()
    }

    /// A tap on a lane (0...23), the bar (`Board.bar`) or the bear-off tray (`Step.off`); nil for a tap elsewhere.
    /// Tapping a checker picks it up, tapping somewhere it can go moves it there, and anything else puts it down.
    func tap(_ lane: Int?) {
        guard let turn, !isAnimating else { return }
        guard let lane, lane == Step.off || (0...Board.bar).contains(lane) else { clearSelection(); return }
        if selection != nil, let route = routes.first(where: { $0.to == lane }) {
            perform(route.steps)
        } else if turn.withheldLanes.contains(lane) {
            clearSelection()
            explainWithheld(turn)
        } else if lane != Step.off, lane != selection, turn.board[Self.player, lane] > 0 {
            select(lane)
        } else {
            clearSelection()
        }
    }

    /// Selects a lane as soon as the player's turn is set up. For screenshots.
    func selectForDemo(_ lane: Int) {
        Task {
            for _ in 0..<40 where turn == nil || isAnimating || dice.isEmpty { try? await Task.sleep(for: .seconds(0.1)) }
            tap(lane)
        }
    }

    /// Picks up the top checker of a lane for dragging. Returns false if it cannot move.
    func beginDrag(_ lane: Int) -> Bool {
        guard let turn, !isAnimating, (0...Board.bar).contains(lane), !turn.routes(from: lane).isEmpty else { return false }
        select(lane)
        draggedID = topChecker(Self.player, Spot(lane: lane, of: Self.player))?.id
        return draggedID != nil
    }

    /// Drops the dragged checker on a lane; it goes back if that is not somewhere it can go.
    func endDrag(on lane: Int?) {
        let route = routes.first { $0.to == lane }
        withAnimation(.snappy(duration: 0.25)) { dragOffset = .zero }
        draggedID = nil
        if let route { perform(route.steps) }
    }

    func undo() {
        guard canUndo, var turn else { return }
        // A checker moved with both dice goes all the way back. A turn picked up from a saved match has no history,
        // so it goes back a step at a time.
        let previous = undoStack.popLast()
        let target = previous?.steps ?? turn.steps.count - 1
        while turn.steps.count > target { turn.undo() }
        self.turn = turn
        clearSelection()
        withAnimation(.snappy(duration: 0.3)) { checkers = previous?.checkers ?? Checker.layout(for: turn.board) }
        syncDice()
        sounds.play(.move)
        save()
    }

    func finishTurn() {
        guard canFinish, let turn else { return }
        commit(turn)
        resume()
    }

    func showHint() {
        guard canHint, let turn else { return }
        let bot = Bot(level: .advanced), context = MatchContext(match, for: Self.player)
        let board = turn.start, dice = (turn.dice[0], turn.dice[1])
        Task {
            let play = await Task.detached { var rng = SystemRandomNumberGenerator(); return bot.choosePlay(board, Self.player, dice: dice, context: context, using: &rng) }.value
            guard self.turn?.start == board else { return }
            hint = Notation.describe(play.steps)
        }
    }

    // MARK: Running the game

    private func run() async throws {
        while true {
            try Task.checkCancellation()
            switch match.phase {
            case .opening:
                try await pause(0.6)
                let roll = match.rollOpening(using: &rng)
                stats.addRoll(roll.white, roll.black, player: roll.white > roll.black)
                save()
                try await throwDice([ShownDie(id: 0, value: roll.white, side: Self.player), ShownDie(id: 1, value: roll.black, side: Self.computer)])
                say(roll.white > roll.black ? String(localized: "You start") : String(localized: "Computer starts"))
                try await pause(1.1)
                say(nil)
                syncDice()

            case .rollOrDouble(Self.computer):
                computerThinking = true
                try await pause(0.5)
                if match.canDouble(Self.computer) {
                    let advice = try await cubeAdvice(onRoll: Self.computer)
                    if advice.double {
                        match.offerDouble()
                        sounds.play(.cube)
                        computerThinking = false
                        save()
                        continue
                    }
                }
                let dice = match.roll(using: &rng)
                stats.addRoll(dice.0, dice.1, player: false)
                save()

            case .rollOrDouble, .doubleOffered(by: Self.computer):
                computerThinking = false
                guard autoplay else { return }
                try await pause(0.4)
                if doubleOfferedToPlayer { match.answerDouble(take: true) } else { _ = match.roll(using: &rng) }

            case .doubleOffered:
                computerThinking = true
                let advice = try await cubeAdvice(onRoll: Self.player)
                try await pause(1.0)
                match.answerDouble(take: advice.take)
                sounds.play(.cube)
                computerThinking = false
                save()
                say(advice.take ? String(localized: "Computer takes") : String(localized: "Computer drops"))
                try await pause(1.2)
                say(nil)

            case .moving(Self.player, let d1, let d2):
                computerThinking = false
                if turn == nil {
                    turn = Turn(board: match.board, side: Self.player, dice: d1, d2)
                    undoStack = []
                    hint = nil
                }
                try await showRoll(Self.player, d1, d2)
                if autoplay, let start = turn {
                    let play = bot.choosePlay(start.start, Self.player, dice: (d1, d2), context: MatchContext(match, for: Self.player), using: &rng)
                    for step in play.steps {
                        turn?.apply(step)
                        animate(step, Self.player)
                        syncDice()
                        try await pause(0.3)
                    }
                    if let turn { commit(turn) }
                    continue
                }
                guard let turn, turn.steps.isEmpty, turn.isFinished else { return }
                say(String(localized: "No legal move"))
                try await pause(1.5)
                say(nil)
                commit(turn)

            case .moving(let side, let d1, let d2):
                computerThinking = true
                try await showRoll(side, d1, d2)
                let bot = bot, board = match.board, context = MatchContext(match, for: side)
                async let thinking = Task.detached { var rng = SystemRandomNumberGenerator(); return bot.choosePlay(board, side, dice: (d1, d2), context: context, using: &rng) }.value
                try await pause(0.55)
                let play = await thinking
                try Task.checkCancellation()
                computerThinking = false
                if play.count == 0 {
                    say(String(localized: "Computer cannot move"))
                    try await pause(1.4)
                    say(nil)
                }
                for step in play.steps {
                    animate(step, side)
                    try await pause(0.45)
                }
                match.play(play.steps)
                dice = []
                save()

            case .gameOver:
                computerThinking = false
                recordResult()
                guard !showingResult else { return }
                try await pause(0.7)
                if let result = match.lastResult { sounds.play(result.winner == Self.player ? .win : .lose) }
                withAnimation(.smooth(duration: 0.4)) { showingResult = true }
                guard autoplay, match.winner == nil else { return }
                try await pause(2)
                nextGame()
                return
            }
        }
    }

    private func cubeAdvice(onRoll side: Side) async throws -> Bot.CubeAdvice {
        let bot = bot, board = match.board, context = MatchContext(match, for: side), centered = match.cube.owner == nil
        let advice = await Task.detached { var rng = SystemRandomNumberGenerator(); return bot.cubeAdvice(board, onRoll: side, cubeCentered: centered, context: context, using: &rng) }.value
        try Task.checkCancellation()
        return advice
    }

    private func pause(_ seconds: Double) async throws {
        if pace > 0 { try await Task.sleep(for: .seconds(seconds * pace)) } else { try Task.checkCancellation() }
    }

    private func say(_ text: String?) {
        withAnimation(.smooth(duration: 0.25)) { message = text }
    }

    /// Puts the mover's dice on the board, tumbling them unless they are already there.
    private func showRoll(_ side: Side, _ d1: Int, _ d2: Int) async throws {
        let wanted = d1 == d2 ? [d1, d1, d1, d1] : [d1, d2]
        guard dice.map(\.value) != wanted || dice.first?.side != side else { syncDice(); return }
        try await throwDice(wanted.enumerated().map { ShownDie(id: $0.offset, value: $0.element, side: side) })
        syncDice()
    }

    private func throwDice(_ final: [ShownDie]) async throws {
        sounds.play(.dice)
        rollCount += 1
        for _ in 0..<6 {
            dice = final.map { ShownDie(id: $0.id, value: Int.random(in: 1...6), side: $0.side) }
            try await pause(0.07)
        }
        dice = final
        try await pause(0.25)
    }

    /// Makes the dice on the board match the turn: the mover's numbers, with the played ones dimmed.
    private func syncDice() {
        guard case .moving(let side, let d1, let d2) = match.phase else { return }
        let values = d1 == d2 ? [d1, d1, d1, d1] : [d1, d2]
        let left = turn?.remaining ?? values
        let shown = values.indices.map { index in
            // A double dims from the right, so the dice still to play stay where they are.
            ShownDie(id: index, value: values[index], side: side, used: d1 == d2 ? index >= left.count : !left.contains(values[index]))
        }
        withAnimation(.smooth(duration: 0.2)) { dice = shown }
    }

    /// Says for a moment which rule is keeping a checker where it is.
    private func explainWithheld(_ turn: Turn) {
        let text = Set(turn.remaining).count == 1 ? String(localized: "As many dice as possible must be played")
            : turn.owed == 2 ? String(localized: "Both dice must be played")
            : String(localized: "The larger die must be played")
        say(text)
        noteTask?.cancel()
        noteTask = Task {
            try? await Task.sleep(for: .seconds(2.5))
            if !Task.isCancelled, message == text { say(nil) }
        }
    }

    private func select(_ lane: Int) {
        let found = turn?.routes(from: lane) ?? []
        if found.isEmpty { clearSelection() } else { selection = lane; routes = found }
    }

    private func clearSelection() {
        selection = nil
        routes = []
    }

    /// Plays steps of the player's turn one after another.
    private func perform(_ steps: [Step]) {
        clearSelection()
        hint = nil
        isAnimating = true
        Task {
            undoStack.append((checkers, turn?.steps.count ?? 0))
            for (index, step) in steps.enumerated() {
                turn?.apply(step)
                animate(step, Self.player)
                syncDice()
                if index < steps.count - 1 { try? await Task.sleep(for: .seconds(0.24 * pace)) }
            }
            isAnimating = false
            save()
            if settings.autoFinish, let turn, turn.isFinished {
                try? await Task.sleep(for: .seconds(0.5 * pace))
                if self.turn?.steps == turn.steps { finishTurn() }
            }
        }
    }

    private func commit(_ turn: Turn) {
        match.play(turn.steps)
        self.turn = nil
        undoStack = []
        hint = nil
        clearSelection()
        dice = []
        save()
    }

    private func topChecker(_ side: Side, _ spot: Spot) -> Checker? {
        checkers.filter { $0.side == side && $0.spot == spot }.max { $0.index < $1.index }
    }

    private func count(_ side: Side, _ spot: Spot) -> Int {
        checkers.count { $0.side == side && $0.spot == spot }
    }

    /// Moves one checker on screen for a step, sending a hit checker to the bar.
    private func animate(_ step: Step, _ side: Side) {
        let from = Spot(lane: step.from, of: side), to = Spot(lane: step.to, of: side)
        guard let mover = topChecker(side, from), let moverIndex = checkers.firstIndex(of: mover) else { return }
        withAnimation(.snappy(duration: 0.34)) {
            if step.hit, let victim = topChecker(side.opponent, to), let victimIndex = checkers.firstIndex(of: victim) {
                checkers[victimIndex].index = count(side.opponent, .bar)
                checkers[victimIndex].spot = .bar
            }
            checkers[moverIndex].index = count(side, to)
            checkers[moverIndex].spot = to
        }
        lastMovedID = mover.id
        if step.hit {
            hitCount += 1
            // The second thump, in time with the thud in the sound.
            Task {
                try? await Task.sleep(for: .seconds(0.14))
                hitLandedCount += 1
            }
        } else if step.to == Step.off {
            bearOffCount += 1
            // A second, firmer tap as the checker drops into the tray.
            Task {
                try? await Task.sleep(for: .seconds(0.26))
                bearOffLandedCount += 1
            }
        } else {
            moveCount += 1
        }
        sounds.play(step.hit ? .hit : step.to == Step.off ? .bearOff : .move)
    }

    private func recordResult() {
        guard match.results.count > recordedGames, let result = match.results.last else { return }
        recordedGames = match.results.count
        stats.addGame(result, level: level, playerWon: result.winner == Self.player, matchOver: match.winner != nil)
        save()
    }

    // MARK: Saving

    private struct Saved: Codable {
        var match: Match
        var level: Level
        var turn: Turn?
        var recordedGames: Int
    }

    private static var saveURL: URL { URL.applicationSupportDirectory.appending(path: "match.json") }

    static var hasSavedMatch: Bool { FileManager.default.fileExists(atPath: saveURL.path) }

    private func save() {
        if match.winner != nil && recordedGames == match.results.count {
            try? FileManager.default.removeItem(at: Self.saveURL)
            return
        }
        guard let data = try? JSONEncoder().encode(Saved(match: match, level: level, turn: turn, recordedGames: recordedGames)) else { return }
        try? FileManager.default.createDirectory(at: URL.applicationSupportDirectory, withIntermediateDirectories: true)
        try? data.write(to: Self.saveURL, options: .atomic)
    }

    /// The match that was in progress when the app last closed, if any.
    static func restore(settings: AppSettings, stats: StatsStore, sounds: SoundPlayer) -> GameModel? {
        guard let data = try? Data(contentsOf: saveURL) else { return nil }
        return restore(from: data, settings: settings, stats: stats, sounds: sounds)
    }

    static func restore(from data: Data, settings: AppSettings, stats: StatsStore, sounds: SoundPlayer) -> GameModel? {
        guard let saved = try? JSONDecoder().decode(Saved.self, from: data) else { return nil }
        return GameModel(saved, settings: settings, stats: stats, sounds: sounds)
    }

    static func discardSavedMatch() {
        try? FileManager.default.removeItem(at: saveURL)
    }

    private init(_ saved: Saved, settings: AppSettings, stats: StatsStore, sounds: SoundPlayer) {
        match = saved.match
        level = saved.level
        bot = Bot(level: saved.level)
        recordedGames = saved.recordedGames
        self.settings = settings; self.stats = stats; self.sounds = sounds
        var resumed: Turn?
        if case .moving(Self.player, _, _) = saved.match.phase, let turn = saved.turn, turn.start == saved.match.board { resumed = turn }
        checkers = Checker.layout(for: resumed?.board ?? saved.match.board)
        turn = resumed
        showingResult = saved.match.phase == .gameOver
    }
}
