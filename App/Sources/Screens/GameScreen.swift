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
            let landscape = proxy.size.width > proxy.size.height
            ZStack {
                LinearGradient(colors: settings.theme.backdrop, startPoint: .top, endPoint: .bottom).ignoresSafeArea()
                if landscape { landscapeLayout(proxy.size) } else { portraitLayout(proxy.size) }
                overlays
            }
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
        .confirmationDialog(resignTitle, isPresented: $confirmingResign, titleVisibility: .visible) {
            Button("Resign", role: .destructive, action: model.resign)
        }
        .sheet(isPresented: $showingSettings) { SettingsScreen() }
    }

    private var resignTitle: String {
        let cost = model.resignationCost
        return "Resign this game and give up \(cost) \(cost == 1 ? "point" : "points")?"
    }

    // MARK: Layouts

    private func portraitLayout(_ size: CGSize) -> some View {
        let width = size.width - 16
        let height = min(width * 1.14, size.height - 230)
        return VStack(spacing: 10) {
            HStack(alignment: .center) {
                menu
                Spacer()
                matchLabel
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
            PlayerBadge(model: model, side: GameModel.computer)
            Spacer(minLength: 0)
            BoardView(model: model).frame(width: width, height: height)
            Spacer(minLength: 0)
            PlayerBadge(model: model, side: GameModel.player)
            controls.frame(height: 54)
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 6)
    }

    private func landscapeLayout(_ size: CGSize) -> some View {
        let height = size.height - 8
        let width = min(height * 1.3, size.width - 250)
        return HStack(spacing: 12) {
            VStack(spacing: 10) {
                HStack { menu; Spacer() }
                PlayerBadge(model: model, side: GameModel.computer, stacked: true)
                Spacer(minLength: 0)
                matchLabel
            }
            .frame(maxWidth: .infinity)
            BoardView(model: model).frame(width: width, height: width / 1.3)
            VStack(spacing: 10) {
                Spacer(minLength: 0)
                controls
                PlayerBadge(model: model, side: GameModel.player, stacked: true)
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.vertical, 4)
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
            Button("Hint", systemImage: "lightbulb", action: model.showHint).disabled(!model.canHint)
            Button("Resign Game", systemImage: "flag") { confirmingResign = true }.disabled(!model.canResign)
            Button("Settings", systemImage: "gearshape") { showingSettings = true }
            Divider()
            Button("Main Menu", systemImage: "house", action: leave)
        } label: {
            Image(systemName: "ellipsis.circle.fill")
                .font(.title)
                .symbolRenderingMode(.hierarchical)
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel("Menu")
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
            Button("Roll", systemImage: "dice", action: model.roll).environment(\.isProminent, true)
        } else if model.turn != nil {
            Button("Undo", systemImage: "arrow.uturn.backward", action: model.undo).disabled(!model.canUndo)
            Button("Done", systemImage: "checkmark", action: model.finishTurn).disabled(!model.canFinish).environment(\.isProminent, model.canFinish)
        } else if model.computerThinking {
            Label("Computer is playing", systemImage: "ellipsis").font(.subheadline).foregroundStyle(.secondary).symbolEffect(.variableColor)
        }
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

        var body: some View {
            configuration.label
                .font(.headline)
                .lineLimit(1)
                .padding(.horizontal, 18)
                .frame(minWidth: 108, maxWidth: wide ? .infinity : nil, minHeight: wide ? 52 : 46)
                .background(prominent ? AnyShapeStyle(accent) : AnyShapeStyle(.white.opacity(0.14)), in: .capsule)
                .foregroundStyle(prominent ? .black : .white)
                .opacity(enabled ? (configuration.isPressed ? 0.7 : 1) : 0.35)
                .contentShape(.capsule)
        }
    }
}
