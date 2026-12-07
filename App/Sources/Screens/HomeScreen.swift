import BackgammonCore
import SwiftUI

/// The main menu.
struct HomeScreen: View {
    let canContinue: Bool
    let continueMatch: () -> Void
    let startMatch: () -> Void

    @Environment(AppSettings.self) private var settings
    /// `-demoSheet stats` opens that sheet at launch, for screenshots.
    @State private var sheet = Sheet(rawValue: UserDefaults.standard.string(forKey: "demoSheet") ?? "")

    private enum Sheet: String, Identifiable {
        case newMatch, stats, settings, rules
        var id: String { rawValue }
    }

    var body: some View {
        GeometryReader { proxy in
            // Side by side whenever the space is wider than tall and wide enough for both; otherwise stacked.
            let landscape = proxy.size.width > proxy.size.height && proxy.size.width >= 560
            let k = ChromeScale.factor(for: proxy.size)
            ZStack {
                LinearGradient(colors: settings.theme.backdrop, startPoint: .top, endPoint: .bottom).ignoresSafeArea()
                if let halves = proxy.foldHalves() {
                    // Half open on a folding iPhone: the title and board on one half, the buttons on the other.
                    ZStack(alignment: .topLeading) {
                        VStack(spacing: 12) {
                            title(size: 40)
                            BoardPreview().aspectRatio(1.3, contentMode: .fit)
                        }
                        .padding(16)
                        .frame(width: halves.main.width, height: halves.main.height)
                        .offset(x: halves.main.minX, y: halves.main.minY)
                        buttons(k)
                            .padding(16)
                            .frame(width: halves.side.width, height: halves.side.height)
                            .offset(x: halves.side.minX, y: halves.side.minY)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                } else {
                    // Portrait stacks title, board and buttons. Landscape keeps the title across the top and puts the
                    // board and the buttons side by side beneath it, centred on each other.
                    VStack(spacing: (landscape ? 10 : 22) * k) {
                        title(size: (landscape ? 38 : 46) * k * k)
                        let layout = landscape ? AnyLayout(HStackLayout(alignment: .center, spacing: 32 * k)) : AnyLayout(VStackLayout(spacing: 22 * k))
                        layout {
                            BoardPreview()
                                .aspectRatio(1.3, contentMode: .fit)
                                // Bigger on big screens, but never so big that it crowds the buttons.
                                .frame(maxWidth: 620 * k, maxHeight: landscape ? proxy.size.height * 0.66 : proxy.size.height * 0.42)
                                .rotation3DEffect(.degrees(landscape ? 0 : 18), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
                                // On a short screen the picture gives way so the buttons always fit.
                                .layoutPriority(-1)
                            buttons(k)
                        }
                    }
                    .padding(landscape ? 12 : 24)
                }
            }
            .modifier(ChromeScale(factor: k))
        }
        .preferredColorScheme(.dark)
        .tint(settings.theme.accent)
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .newMatch: NewMatchSheet(start: startMatch)
            case .stats: StatsScreen()
            case .settings: SettingsScreen()
            case .rules: RulesScreen()
            }
        }
    }

    private func title(size: CGFloat) -> some View {
        Text("Backgammon")
            .font(.system(size: size, weight: .bold, design: .serif))
            .foregroundStyle(LinearGradient(colors: [.white, settings.theme.accent], startPoint: .top, endPoint: .bottom))
            .minimumScaleFactor(0.6)
            .lineLimit(1)
    }

    private func buttons(_ k: CGFloat) -> some View {
        VStack(spacing: 12) {
            if canContinue {
                Button("Continue Match", systemImage: "play.fill", action: continueMatch).environment(\.isProminent, true)
            }
            Button("New Match", systemImage: "plus") { sheet = .newMatch }.environment(\.isProminent, !canContinue)
            HStack(spacing: 12) {
                Button("Stats", systemImage: "chart.bar.fill") { sheet = .stats }
                Button("Rules", systemImage: "book.fill") { sheet = .rules }
            }
            Button("Settings", systemImage: "gearshape.fill") { sheet = .settings }
        }
        .buttonStyle(ControlButtonStyle(accent: settings.theme.accent, wide: true))
        .frame(maxWidth: 340 * k)
    }
}

/// A board set up for a new game, as decoration.
struct BoardPreview: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        GeometryReader { proxy in
            let layout = BoardLayout(size: proxy.size, mirrored: settings.homeOnLeft)
            let checkers = Checker.layout(for: .start)
            ZStack {
                BoardBackground(layout: layout, theme: settings.theme)
                ForEach(checkers) { checker in
                    let count = checkers.count { $0.side == checker.side && $0.spot == checker.spot }
                    CheckerView(colors: (checker.side == GameModel.player) != settings.playDark ? settings.theme.light : settings.theme.dark, size: layout.checkerSize(checker.spot))
                        .position(layout.center(checker.spot, side: checker.side, index: checker.index, count: count))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
