import BackgammonCore
import SwiftUI

/// Switches between the main menu and the match being played.
struct RootView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(StatsStore.self) private var stats
    @State private var sounds = SoundPlayer()
    @State private var game: GameModel?
    @State private var hasSavedMatch = GameModel.hasSavedMatch

    var body: some View {
        ZStack {
            if let game {
                GameScreen(model: game, leave: leave, rematch: startMatch)
                    .id(ObjectIdentifier(game))
                    .transition(.opacity)
            } else {
                HomeScreen(canContinue: hasSavedMatch, continueMatch: continueMatch, startMatch: startMatch)
                    .transition(.opacity)
            }
        }
        .modifier(DemoFrame())
        .animation(.smooth(duration: 0.35), value: game.map(ObjectIdentifier.init))
        .onChange(of: settings.soundOn, initial: true) { _, on in sounds.enabled = on }
        .task { openDemoIfAsked() }
    }

    private func startMatch() {
        game?.stop()
        GameModel.discardSavedMatch()
        game = GameModel(length: settings.matchLength, cubeEnabled: settings.cubeEnabled, level: settings.level, settings: settings, stats: stats, sounds: sounds)
    }

    private func continueMatch() {
        game = GameModel.restore(settings: settings, stats: stats, sounds: sounds)
        if game == nil { hasSavedMatch = false }
    }

    private func leave() {
        game?.stop()
        game = nil
        hasSavedMatch = GameModel.hasSavedMatch
    }

    /// `-demo <name>` opens a prepared position, for screenshots and testing. See `Demo`.
    private func openDemoIfAsked() {
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: "demoLandscape") {
            let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
            scene?.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight))
        }
        if defaults.bool(forKey: "demoAutoplay") {
            startMatch()
            game?.autoplay = true
            if defaults.bool(forKey: "demoFrozen") { game?.pace = 0.02 }
        }
        guard let name = defaults.string(forKey: "demo"), let data = Demo.savedMatch(named: name) else { return }
        game = GameModel.restore(from: data, settings: settings, stats: stats, sounds: sounds)
        if defaults.bool(forKey: "demoFrozen") { game?.pace = 0 }
        if defaults.object(forKey: "demoSelect") != nil { game?.selectForDemo(defaults.integer(forKey: "demoSelect")) }
    }
}

/// `-demoFrame 466x678` draws the app in a box of that many points, scaled to fit the screen, to preview layouts for
/// screens this simulator does not have.
private struct DemoFrame: ViewModifier {
    private let size: CGSize? = {
        let parts = (UserDefaults.standard.string(forKey: "demoFrame") ?? "").split(separator: "x").compactMap { Double($0) }
        return parts.count == 2 ? CGSize(width: parts[0], height: parts[1]) : nil
    }()

    func body(content: Content) -> some View {
        if let size {
            GeometryReader { proxy in
                let scale = min(proxy.size.width / size.width, proxy.size.height / size.height, 1)
                content
                    .frame(width: size.width, height: size.height)
                    .clipped()
                    .border(.red)
                    .scaleEffect(scale)
                    .frame(width: proxy.size.width, height: proxy.size.height)
            }
        } else {
            content
        }
    }
}
