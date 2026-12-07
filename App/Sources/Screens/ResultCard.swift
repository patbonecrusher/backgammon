import BackgammonCore
import SwiftUI

/// The end of a game or of the match: who won, how much, and the score.
struct ResultCard: View {
    let model: GameModel
    let result: GameResult
    let leave: () -> Void
    let rematch: () -> Void

    @Environment(AppSettings.self) private var settings
    @Environment(\.chromeScale) private var k
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var playerWon: Bool { result.winner == GameModel.player }
    private var matchOver: Bool { model.match.winner != nil }

    private var headline: String {
        if matchOver { return playerWon ? String(localized: "You win the match!") : String(localized: "Computer wins the match") }
        return playerWon ? String(localized: "You win the game") : String(localized: "Computer wins the game")
    }

    private var detail: String {
        let points = Phrase.points(result.points)
        switch result.reason {
        case .droppedDouble:
            return playerWon ? String(localized: "The computer dropped the double. \(points).") : String(localized: "You dropped the double. \(points).")
        case .resigned: return String(localized: "You resigned. \(points).")
        case .boreOff:
            let worth = result.cube > 1 ? String(localized: "Worth \(points) with the cube on \(result.cube).") : String(localized: "Worth \(points).")
            switch result.kind {
            case .backgammon: return String(localized: "Backgammon!") + " " + worth
            case .gammon: return String(localized: "Gammon!") + " " + worth
            case .single: return worth
            }
        }
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            if matchOver && playerWon && !reduceMotion { ConfettiView(colors: [settings.theme.accent, settings.theme.pointA, settings.theme.pointB, .white]) }
            VStack(spacing: 14) {
                Image(systemName: matchOver ? (playerWon ? "trophy.fill" : "flag.checkered") : (playerWon ? "star.fill" : "circle.slash"))
                    .font(.system(size: 40 * k))
                    .foregroundStyle(playerWon ? settings.theme.accent : .secondary)
                    .accessibilityHidden(true)
                Text(headline).font(.title2.weight(.bold)).multilineTextAlignment(.center)
                Text(detail).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                HStack(spacing: 18) {
                    score("You", model.match.score(GameModel.player))
                    Text("–").font(.title).foregroundStyle(.secondary).accessibilityHidden(true)
                    score("Computer", model.match.score(GameModel.computer))
                }
                if !matchOver && model.match.length > 1 {
                    Text("Playing to \(model.match.length)").font(.caption).foregroundStyle(.secondary)
                }
                HStack(spacing: 10) {
                    if matchOver {
                        Button("Menu", action: leave)
                        Button("New Match", action: rematch).environment(\.isProminent, true)
                    } else {
                        Button("Next Game", action: model.nextGame).environment(\.isProminent, true)
                    }
                }
                .buttonStyle(ControlButtonStyle(accent: settings.theme.accent))
                .padding(.top, 4)
            }
            .padding(22 * k)
            .frame(maxWidth: 330 * k)
            .background(.regularMaterial, in: .rect(cornerRadius: 24))
            .shadow(color: .black.opacity(0.5), radius: 24, y: 10)
            .padding()
        }
    }

    private func score(_ name: LocalizedStringKey, _ value: Int) -> some View {
        VStack(spacing: 0) {
            Text("\(value)").font(.system(size: 40 * k, weight: .bold, design: .rounded).monospacedDigit())
            Text(name).font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
