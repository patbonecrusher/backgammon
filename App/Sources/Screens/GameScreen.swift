import BackgammonCore
import SwiftUI

/// The match in play: the board, both scores and the controls. Lays itself out for portrait or landscape.
struct GameScreen: View {
    let model: GameModel
    let leave: () -> Void
    let rematch: () -> Void

    @Environment(AppSettings.self) private var settings
    @Environment(\.scenePhase) private var scenePhase
    @State private var confirmingResign = false
    @State private var showingSettings = false

    var body: some View {
        GeometryReader { proxy in
            let k = ChromeScale.factor(for: proxy.size)
            ZStack {
                LinearGradient(colors: settings.theme.backdrop, startPoint: .top, endPoint: .bottom).ignoresSafeArea()
                if let halves = proxy.foldHalves() {
                    foldedLayout(boardArea: halves.main, panelArea: halves.side)
                } else {
                    switch arrangement(for: proxy.size, insets: proxy.safeAreaInsets, k) {
                    case .stacked(let board): stackedLayout(board, k)
                    case .compact(let board): compactLayout(board, k)
                    case .beside(let board): besideLayout(board, k, in: proxy.size, insets: proxy.safeAreaInsets)
                    }
                    overlays
                }
            }
            .modifier(ChromeScale(factor: k))
        }
        .preferredColorScheme(.dark)
        .tint(settings.theme.accent)
        .sensoryFeedback(.impact(weight: .light), trigger: model.moveCount) { _, _ in settings.hapticsOn }
        .sensoryFeedback(.impact(flexibility: .rigid, intensity: 1), trigger: model.hitCount) { _, _ in settings.hapticsOn }
        .sensoryFeedback(.impact(weight: .heavy, intensity: 1), trigger: model.hitLandedCount) { _, _ in settings.hapticsOn }
        .sensoryFeedback(.impact(weight: .medium, intensity: 1), trigger: model.bearOffCount) { _, _ in settings.hapticsOn }
        .sensoryFeedback(.impact(flexibility: .solid, intensity: 1), trigger: model.bearOffLandedCount) { _, _ in settings.hapticsOn }
        .sensoryFeedback(.impact(flexibility: .rigid), trigger: model.rollCount) { _, _ in settings.hapticsOn }
        .sensoryFeedback(trigger: model.showingResult) { _, shown in
            guard shown, settings.hapticsOn else { return nil }
            return model.match.lastResult?.winner == GameModel.player ? .success : .error
        }
        .onChange(of: scenePhase) { _, phase in if phase != .active { model.stop() } else { model.resume() } }
        .onAppear { model.resume() }
        .onDisappear { model.stop() }
        .sheet(isPresented: $showingSettings) { SettingsScreen() }
    }

    private var resignTitle: String {
        let cost = model.resignationCost
        return cost == 1 ? String(localized: "Resign this game and give up 1 point?") : String(localized: "Resign this game and give up \(cost) points?")
    }

    // MARK: Layouts

    /// How the screen is laid out, each with the size the board gets.
    private enum Arrangement {
        /// Names and scores above and below the board, on separate rows. For tall screens.
        case stacked(CGSize)
        /// The same, squeezed into one row above and one below. For screens that are wide but short,
        /// such as the outer display of a folding iPhone.
        case compact(CGSize)
        /// Names and scores in a column left of the board, menu and hint in a strip right of it, and the turn's
        /// buttons on the board itself. For wide screens.
        case beside(CGSize)
    }

    /// Picks the arrangement that gives the largest checkers in the space available, whatever the device or rotation.
    private func arrangement(for size: CGSize, insets: EdgeInsets, _ k: CGFloat) -> Arrangement {
        func checker(_ board: CGSize) -> CGFloat { BoardLayout(size: board, mirrored: false).checker }
        func boardBetweenRows(taking rows: CGFloat) -> CGSize {
            let height = max(size.height - rows, 120)
            // As wide as the screen, but never much flatter than a real board.
            let width = max(min(size.width - 16, height / 0.78), 120)
            return CGSize(width: width, height: min(width * 1.14, height))
        }
        let stacked = boardBetweenRows(taking: 256 * k), compact = boardBetweenRows(taking: 166 * k)
        // Beside the board the screen is used out to its trailing and bottom edges: see `besideLayout`.
        let besideHeight = size.height + insets.bottom - 24
        let besideRoom = Self.besideWidth(size, insets) - (Self.badgeColumn + Self.iconStrip) * k - 38 - Self.besideLeading(insets)
        // A phone is much wider than a board, so there the board stretches a little to take up the width.
        let besideWidth = max(min(besideHeight * 1.5, besideRoom), 120)
        // On an iPad the width runs out first, so the board grows taller, up to square, to use the height.
        let beside = CGSize(width: besideWidth, height: min(besideHeight, k > 1 ? besideWidth : besideWidth / 1.3))

        var best = checker(stacked) >= checker(compact) * 0.97 ? Arrangement.stacked(stacked) : .compact(compact)
        if checker(beside) > max(checker(stacked), checker(compact)) * 1.03 { best = .beside(beside) }
        return best
    }

    /// Half open on a folding iPhone: the whole board on one half, everything else on the other.
    private func foldedLayout(boardArea: CGRect, panelArea: CGRect) -> some View {
        let height = boardArea.height - 12
        let width = min(boardArea.width - 16, height / 0.72)
        return ZStack(alignment: .topLeading) {
            BoardView(model: model)
                .frame(width: width, height: min(width * 1.14, height))
                .frame(width: boardArea.width, height: boardArea.height)
                .offset(x: boardArea.minX, y: boardArea.minY)
            ZStack {
                VStack(spacing: 10) {
                    HStack(alignment: .center) {
                        menu
                        Spacer()
                        matchLabel
                        Spacer()
                        hintButton
                    }
                    PlayerBadge(model: model, side: GameModel.computer)
                    PlayerBadge(model: model, side: GameModel.player)
                    controls.frame(height: 54)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: 460)
                .padding(8)
                overlays
            }
            .frame(width: panelArea.width, height: panelArea.height)
            .offset(x: panelArea.minX, y: panelArea.minY)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func stackedLayout(_ board: CGSize, _ k: CGFloat) -> some View {
        VStack(spacing: 10) {
            HStack(alignment: .center) {
                menu
                Spacer()
                matchLabel
                Spacer()
                hintButton
            }
            PlayerBadge(model: model, side: GameModel.computer)
            Spacer(minLength: 0)
            BoardView(model: model).frame(width: board.width, height: board.height)
            Spacer(minLength: 0)
            PlayerBadge(model: model, side: GameModel.player)
            controls.frame(height: 54 * k)
        }
        .frame(maxWidth: max(board.width, 420))
        .padding(.horizontal, 8)
        .padding(.bottom, 6)
    }

    private func compactLayout(_ board: CGSize, _ k: CGFloat) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                menu
                PlayerBadge(model: model, side: GameModel.computer)
                hintButton
            }
            matchLabel.font(.caption)
            Spacer(minLength: 0)
            BoardView(model: model).frame(width: board.width, height: board.height)
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                PlayerBadge(model: model, side: GameModel.player)
                // The buttons keep their side-by-side width; the badge takes what is left.
                controls.layoutPriority(1)
            }
            .frame(height: 54 * k)
        }
        .frame(maxWidth: max(board.width, 420))
        .padding(.horizontal, 8)
        .padding(.bottom, 4)
    }

    /// Width of the column of names and scores beside a landscape board, before `ChromeScale`.
    private static let badgeColumn: CGFloat = 160
    /// Width of the strip that holds the menu and hint buttons on the other side.
    private static let iconStrip: CGFloat = 44

    /// True where the leading edge has a band kept clear for the sensor housing: an iPhone on its side.
    private static func reclaimsLeading(_ insets: EdgeInsets) -> Bool { insets.leading > 30 }
    /// The width the landscape layout has, which runs past the safe area on the trailing side and into such a band.
    private static func besideWidth(_ size: CGSize, _ insets: EdgeInsets) -> CGFloat {
        size.width + insets.trailing + (reclaimsLeading(insets) ? insets.leading : 0)
    }
    /// Margin at the leading edge: enough in the band to keep a badge's corners inside the screen's rounded ones.
    private static func besideLeading(_ insets: EdgeInsets) -> CGFloat { reclaimsLeading(insets) ? 24 : 12 }

    /// The two side strips have fixed widths and the board takes the rest, so nothing beside it can be squeezed
    /// off the screen. The turn's buttons lie on the board, which leaves the strips to badges and icons.
    ///
    /// On an iPhone the column of badges runs into the band beside the Dynamic Island, which would otherwise be an
    /// empty gap. The badges lie above and below the island; what is level with it keeps clear.
    private func besideLayout(_ board: CGSize, _ k: CGFloat, in size: CGSize, insets: EdgeInsets) -> some View {
        let leading = Self.besideLeading(insets)
        // The column takes what the board leaves, within reason, so the screen is filled from edge to edge.
        let spare = Self.besideWidth(size, insets) - board.width - Self.iconStrip * k - 38 - leading
        let column = min(max(spare, Self.badgeColumn * k), 240 * k)
        let island = Self.reclaimsLeading(insets) ? max(insets.leading - leading, 0) : 0
        return HStack(spacing: 12) {
            VStack(spacing: 10) {
                PlayerBadge(model: model, side: GameModel.computer, stacked: true)
                Spacer(minLength: 0)
                Group {
                    matchLabel
                    if showsThinking { thinkingLabel.multilineTextAlignment(.center) }
                }
                .padding(.leading, island)
                Spacer(minLength: 0)
                PlayerBadge(model: model, side: GameModel.player, stacked: true)
            }
            .frame(width: column)
            BoardView(model: model, actionsOnBoard: true).frame(width: board.width, height: board.height)
            VStack(spacing: 8) {
                menu
                hintButton
                Spacer(minLength: 0)
            }
            .frame(width: Self.iconStrip * k)
        }
        .padding(.leading, leading)
        .padding(.trailing, 14)
        // The same margin above and below, and the menu and hint in the band beside the screen's rounded corners,
        // which would otherwise be left empty.
        .padding(.vertical, 12)
        .ignoresSafeArea(.container, edges: Self.reclaimsLeading(insets) ? [.bottom, .horizontal] : [.bottom, .trailing])
    }

    // MARK: Pieces

    private var matchLabel: some View {
        VStack(spacing: 2) {
            Text(model.match.length == 1 ? "Single game" : "Match to \(model.match.length)")
                .font(.subheadline.weight(.semibold))
            if model.match.isCrawford {
                Text("Crawford game: no doubling").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
    }

    private var menu: some View {
        Menu {
            Button("Resign Game", systemImage: "flag") { confirmingResign = true }.disabled(!model.canResign)
            Button("Settings", systemImage: "gearshape") { showingSettings = true }
            Divider()
            Button("Main Menu", systemImage: "house", action: leave)
        } label: {
            Image(systemName: "line.3.horizontal.circle.fill")
                .font(.title)
                .symbolRenderingMode(.hierarchical)
                .frame(minWidth: 44, minHeight: 44)
        }
        .accessibilityLabel("Menu")
        // On the menu button, so that on an iPad the question appears beside it rather than mid-screen.
        .confirmationDialog(resignTitle, isPresented: $confirmingResign, titleVisibility: .visible) {
            Button("Resign", role: .destructive, action: model.resign)
        }
    }

    /// Suggests a play. Out in the open rather than in the menu, since it is the one thing asked for mid-turn.
    private var hintButton: some View {
        Button(action: model.showHint) {
            Image(systemName: "lightbulb.circle.fill")
                .font(.title)
                .symbolRenderingMode(.hierarchical)
                .frame(minWidth: 44, minHeight: 44)
        }
        .disabled(!model.canHint)
        .opacity(model.canHint ? 1 : 0.35)
        .accessibilityLabel("Hint")
    }

    /// The buttons for whatever the player can do right now.
    private var controls: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { controlButtons }
            VStack(spacing: 8) { controlButtons }
        }
        .buttonStyle(ControlButtonStyle(accent: settings.theme.accent))
        .animation(.smooth(duration: 0.2), value: model.playerOnRoll)
    }

    @ViewBuilder
    private var controlButtons: some View {
        if model.playerOnRoll {
            if model.canDouble { Button("Double", systemImage: "arrow.up.right.square", action: model.double) }
            Button("Roll", systemImage: "dice", action: model.roll).environment(\.isProminent, true).keyboardShortcut(.space, modifiers: [])
        } else if model.turn != nil {
            Button("Undo", systemImage: "arrow.uturn.backward", action: model.undo).disabled(!model.canUndo).keyboardShortcut("z", modifiers: .command)
            Button("Done", systemImage: "checkmark", action: model.finishTurn).disabled(!model.canFinish).environment(\.isProminent, model.canFinish).keyboardShortcut(.space, modifiers: [])
        } else if model.computerThinking {
            thinkingLabel
        }
    }

    private var showsThinking: Bool { !model.playerOnRoll && model.turn == nil && model.computerThinking }

    private var thinkingLabel: some View {
        Label("Computer is playing", systemImage: "ellipsis").font(.subheadline).foregroundStyle(.secondary).symbolEffect(.variableColor)
    }

    @ViewBuilder
    private var overlays: some View {
        if let text = model.hint ?? model.message {
            Text(model.hint != nil ? "Hint: \(text)" : text)
                .font(.headline)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial, in: .capsule)
                .shadow(radius: 8)
                .transition(.scale(scale: 0.9).combined(with: .opacity))
                .allowsHitTesting(false)
                .zIndex(5)
        }
        if model.doubleOfferedToPlayer {
            DoubleOfferCard(model: model).transition(.scale(scale: 0.9).combined(with: .opacity)).zIndex(6)
        }
        if model.showingResult, let result = model.match.results.last {
            ResultCard(model: model, result: result, leave: leave, rematch: rematch).transition(.opacity).zIndex(7)
        }
    }
}

extension EnvironmentValues {
    /// Marks the button for the main action, which `ControlButtonStyle` fills with the accent colour.
    @Entry var isProminent = false
}

/// The capsule buttons under the board. The main action is filled with the theme's accent colour.
struct ControlButtonStyle: ButtonStyle {
    let accent: Color
    /// Fill the available width, as the menu buttons do.
    var wide = false

    func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration, accent: accent, wide: wide) }

    private struct Face: View {
        let configuration: Configuration
        let accent: Color
        let wide: Bool
        @Environment(\.isProminent) private var prominent
        @Environment(\.isEnabled) private var enabled
        @Environment(\.chromeScale) private var k

        var body: some View {
            configuration.label
                .font(.headline)
                .lineLimit(1)
                // Some languages need more room than English ("Estadísticas").
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 18 * k)
                .frame(minWidth: 108 * k, maxWidth: wide ? .infinity : nil, minHeight: (wide ? 52 : 46) * k)
                .background(prominent ? AnyShapeStyle(accent) : AnyShapeStyle(.white.opacity(0.14)), in: .capsule)
                .foregroundStyle(prominent ? .black : .white)
                .opacity(enabled ? (configuration.isPressed ? 0.7 : 1) : 0.35)
                .contentShape(.capsule)
        }
    }
}
