import BackgammonCore
import SwiftUI

/// The board with everything on it, and the taps and drags that move checkers.
struct BoardView: View {
    let model: GameModel
    /// Put Undo, Done and Double on the board, for layouts with no row of buttons under it.
    var actionsOnBoard = false
    @Environment(AppSettings.self) private var settings
    @Environment(\.chromeScale) private var k
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragging = false
    /// True once a slide has turned out not to start on a movable checker, so it is not tested again.
    @State private var dragRejected = false

    var body: some View {
        GeometryReader { proxy in
            let layout = BoardLayout(size: proxy.size, mirrored: settings.homeOnLeft)
            let theme = settings.theme
            ZStack {
                BoardBackground(layout: layout, theme: theme)
                    .equatable()
                destinations(layout, theme)
                checkers(layout, theme)
                cube(layout)
                dice(layout, theme)
                rollPrompt(layout, theme)
                accessibilityTargets(layout)
                if actionsOnBoard { actions(layout, theme) }
            }
            .contentShape(.rect)
            .gesture(moveGesture(layout))
        }
    }

    // MARK: Layers

    private func colors(_ side: Side, _ theme: BoardTheme) -> [Color] {
        (side == GameModel.player) != settings.playDark ? theme.light : theme.dark
    }

    private func checkers(_ layout: BoardLayout, _ theme: BoardTheme) -> some View {
        let counts = Dictionary(grouping: model.checkers) { StackKey(side: $0.side, spot: $0.spot) }.mapValues(\.count)
        let movable = settings.showMovable ? model.movableLanes : []
        return ForEach(model.checkers) { checker in
            let count = counts[StackKey(side: checker.side, spot: checker.spot)] ?? 1
            let isTop = checker.index == count - 1
            let lane = playerLane(checker)
            let dragged = checker.id == model.draggedID
            CheckerView(colors: colors(checker.side, theme), size: layout.checkerSize(checker.spot),
                        ringed: isTop && lane != nil && (lane == model.selection || movable.contains(lane ?? -1)),
                        ringColor: lane == model.selection ? .white : theme.accent)
                .scaleEffect(dragged ? 1.25 : 1)
                .position(layout.center(checker.spot, side: checker.side, index: checker.index, count: count))
                .offset(dragged ? model.dragOffset : .zero)
                .zIndex(dragged ? 200 : checker.id == model.lastMovedID ? 100 : Double(checker.index))
        }
        .accessibilityHidden(true)
    }

    /// The player's lane a checker is on, if it is one the player could pick up.
    private func playerLane(_ checker: Checker) -> Int? {
        guard checker.side == GameModel.player else { return nil }
        switch checker.spot {
        case .point(let lane): return lane
        case .bar: return Board.bar
        case .off: return nil
        }
    }

    /// Markers where the picked-up checker can land.
    private func destinations(_ layout: BoardLayout, _ theme: BoardTheme) -> some View {
        ForEach(model.routes, id: \.to) { route in
            if route.to == Step.off {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(theme.accent, lineWidth: 2.5)
                    .shadow(color: theme.accent, radius: 5)
                    .frame(width: layout.tray, height: layout.pointLength)
                    .position(x: layout.trayX, y: layout.size.height - layout.frame - layout.pointLength / 2)
            } else {
                let hit = route.steps.last?.hit == true
                let count = hit ? 0 : model.board[GameModel.player, route.to]
                Circle()
                    .fill(theme.accent.opacity(0.35))
                    .strokeBorder(theme.accent, lineWidth: 2.5)
                    .shadow(color: theme.accent, radius: 5)
                    .frame(width: layout.checker * 0.9, height: layout.checker * 0.9)
                    .position(layout.center(.point(route.to), side: GameModel.player, index: count, count: count + 1))
                    .zIndex(150)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func dice(_ layout: BoardLayout, _ theme: BoardTheme) -> some View {
        ForEach(model.dice) { die in
            let face = colors(die.side, theme)
            DieView(value: die.value, size: layout.dieSize, colors: face, pips: face[0].isLight ? Color(hex: 0x1B1B1F) : .white)
                .rotationEffect(.degrees(reduceMotion ? 0 : Double((model.rollCount * 37 + die.id * 53) % 24 - 12)))
                .opacity(die.used ? 0.35 : 1)
                .position(layout.dieCenter(die.id, of: model.dice.count, side: die.side))
                .zIndex(120)
                .transition(.scale.combined(with: .opacity))
        }
        .allowsHitTesting(false)
    }

    /// Faint dice inviting the player to roll.
    @ViewBuilder
    private func rollPrompt(_ layout: BoardLayout, _ theme: BoardTheme) -> some View {
        if model.playerOnRoll {
            let center = layout.dieCenter(0, of: 1, side: GameModel.player)
            Button(action: model.roll) {
                Label("Roll", systemImage: "dice.fill")
                    .font(.headline)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(theme.accent, in: .capsule)
                    .foregroundStyle(.black)
                    .shadow(color: .black.opacity(0.4), radius: 5, y: 3)
            }
            .position(center)
            .zIndex(130)
            .transition(.scale.combined(with: .opacity))
        }
    }

    /// Undo and Done while the player moves, Double before the roll: in the half of the board the dice leave free.
    private func actions(_ layout: BoardLayout, _ theme: BoardTheme) -> some View {
        let field = layout.actionField(side: GameModel.player)
        return HStack(spacing: 8) {
            if model.playerOnRoll {
                if model.canDouble { Button("Double", systemImage: "arrow.up.right.square", action: model.double) }
            } else if model.turn != nil {
                Button("Undo", systemImage: "arrow.uturn.backward", action: model.undo)
                    .labelStyle(.iconOnly)
                    .disabled(!model.canUndo)
                    .keyboardShortcut("z", modifiers: .command)
                // Apart, at either end of the half board, so a thumb aiming for one does not land on the other.
                Spacer(minLength: 8)
                // Words only: with its symbol the button would fill what a phone's half board has left.
                Button("Done", action: model.finishTurn)
                    .disabled(!model.canFinish)
                    .environment(\.isProminent, model.canFinish)
                    .keyboardShortcut(.space, modifiers: [])
                    // Before the gap between them: the label is shortened only when the half board is too narrow.
                    .layoutPriority(1)
            }
        }
        .buttonStyle(BoardButtonStyle(accent: theme.accent, height: min(max(layout.midStrip - 6, 34), 46 * k)))
        .frame(width: field.width - layout.point * 0.4)
        .position(x: field.midX, y: field.midY)
        .zIndex(130)
        .animation(.smooth(duration: 0.2), value: model.playerOnRoll)
    }

    private func cube(_ layout: BoardLayout) -> some View {
        Group {
            if model.match.cubeEnabled {
                CubeView(value: model.match.cube.value, size: layout.cubeSize)
                    .opacity(model.match.isCrawford ? 0.4 : 1)
                    .position(layout.cubeCenter(owner: model.match.cube.owner))
                    .zIndex(140)
                    .animation(.snappy(duration: 0.4), value: model.match.cube)
            }
        }
    }

    // MARK: Input

    /// One gesture for both ways of moving: tap a checker then where it should go, or drag it there.
    /// Touches snap to the nearest checker that can move or the nearest place the picked-up checker can land.
    private func moveGesture(_ layout: BoardLayout) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let distance = hypot(value.translation.width, value.translation.height)
                if !dragging, !dragRejected, distance > 12 {
                    if let lane = layout.nearestLane(to: value.startLocation, among: model.movableLanes, reach: layout.point * 0.7) {
                        dragging = model.beginDrag(lane)
                    }
                    dragRejected = !dragging
                }
                // The checker rides above the finger so it stays visible.
                if dragging { model.dragOffset = CGSize(width: value.translation.width, height: value.translation.height - layout.checker * 0.9) }
            }
            .onEnded { value in
                let landings = model.routes.map(\.to)
                if dragging {
                    // Aim is judged by the finger or by the lifted checker, whichever is nearer to somewhere legal.
                    let lifted = CGPoint(x: value.location.x, y: value.location.y - layout.checker * 0.9)
                    model.endDrag(on: layout.nearestLane(to: value.location, among: landings, reach: layout.point * 0.8)
                        ?? layout.nearestLane(to: lifted, among: landings, reach: layout.point * 0.8))
                } else {
                    // A tap goes to the nearest landing place or movable checker; the model works out which it is.
                    model.tap(layout.nearestLane(to: value.location, among: landings + Array(model.movableLanes) + Array(model.withheldLanes), reach: layout.point * 0.5))
                }
                dragging = false
                dragRejected = false
            }
    }

    /// Invisible buttons over each point, the bar and the tray, so the board can be played with VoiceOver.
    private func accessibilityTargets(_ layout: BoardLayout) -> some View {
        ForEach([Board.bar, Step.off] + Array(0..<24), id: \.self) { lane in
            let rect = layout.hitRect(lane)
            Color.clear
                .frame(width: rect.width, height: rect.height)
                .position(x: rect.midX, y: rect.midY)
                .accessibilityElement()
                .accessibilityLabel(describe(lane))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { model.tap(lane) }
        }
        .allowsHitTesting(false)
    }

    private func describe(_ lane: Int) -> String {
        let board = model.board
        let landing = model.routes.contains { $0.to == lane } ? String(localized: ", can move here") : ""
        if lane == Step.off { return String(localized: "Bear-off tray, you \(board.off(GameModel.player)), computer \(board.off(GameModel.computer))") + landing }
        if lane == Board.bar { return String(localized: "Bar, you \(board.bar(GameModel.player)), computer \(board.bar(GameModel.computer))") }
        let mine = board[GameModel.player, lane], theirs = board[GameModel.computer, 23 - lane]
        let contents = mine > 0 ? String(localized: "\(mine) of yours") : theirs > 0 ? String(localized: "\(theirs) of the computer's") : String(localized: "empty")
        return String(localized: "Point \(lane + 1), \(contents)") + (lane == model.selection ? String(localized: ", selected") : "") + landing
    }
}

private struct StackKey: Hashable {
    let side: Side
    let spot: Spot
}

extension Color {
    /// True for colours that need dark text or pips on top of them.
    var isLight: Bool {
        let resolved = resolve(in: EnvironmentValues())
        return 0.299 * resolved.red + 0.587 * resolved.green + 0.114 * resolved.blue > 0.6
    }
}
