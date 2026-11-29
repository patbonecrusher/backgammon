import BackgammonCore
import SwiftUI

/// The main menu.
struct HomeScreen: View {
    let canContinue: Bool
    let continueMatch: () -> Void
    let startMatch: () -> Void

    @Environment(AppSettings.self) private var settings
    @State private var sheet: Sheet?

    private enum Sheet: String, Identifiable {
        case newMatch, stats, settings, rules
        var id: String { rawValue }
    }

    var body: some View {
        GeometryReader { proxy in
            let landscape = proxy.size.width > proxy.size.height
            ZStack {
                LinearGradient(colors: settings.theme.backdrop, startPoint: .top, endPoint: .bottom).ignoresSafeArea()
                // Portrait stacks title, board and buttons. Landscape keeps the title across the top and puts the
                // board and the buttons side by side beneath it, centred on each other.
                VStack(spacing: landscape ? 10 : 22) {
                    Text("Backgammon")
                        .font(.system(size: landscape ? 38 : 46, weight: .bold, design: .serif))
                        .foregroundStyle(LinearGradient(colors: [.white, settings.theme.accent], startPoint: .top, endPoint: .bottom))
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                    let layout = landscape ? AnyLayout(HStackLayout(alignment: .center, spacing: 32)) : AnyLayout(VStackLayout(spacing: 22))
                    layout {
                        BoardPreview()
                            .aspectRatio(1.3, contentMode: .fit)
                            .frame(maxHeight: landscape ? proxy.size.height * 0.66 : proxy.size.height * 0.3)
                            .rotation3DEffect(.degrees(landscape ? 0 : 18), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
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
                        .frame(maxWidth: 320)
                    }
                }
                .padding(landscape ? 12 : 24)
            }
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
