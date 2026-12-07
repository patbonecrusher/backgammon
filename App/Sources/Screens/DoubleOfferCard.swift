import SwiftUI

/// Shown when the computer doubles: take the cube and play on for twice the stake, or give up the game.
struct DoubleOfferCard: View {
    let model: GameModel
    @Environment(AppSettings.self) private var settings
    @Environment(\.chromeScale) private var k

    var body: some View {
        let stake = model.match.cube.value
        VStack(spacing: 14) {
            CubeView(value: stake * 2, size: 52 * k)
            Text("Computer doubles").font(.title3.weight(.bold))
            Text(stake == 1
                 ? "Take, and the game is worth \(stake * 2) points with the cube on your side. Drop, and you lose 1 point now."
                 : "Take, and the game is worth \(stake * 2) points with the cube on your side. Drop, and you lose \(stake) points now.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button("Drop") { model.answerDouble(take: false) }
                Button("Take") { model.answerDouble(take: true) }.environment(\.isProminent, true)
            }
            .buttonStyle(ControlButtonStyle(accent: settings.theme.accent))
        }
        .padding(20 * k)
        .frame(maxWidth: 320 * k)
        .background(.regularMaterial, in: .rect(cornerRadius: 22))
        .shadow(color: .black.opacity(0.5), radius: 20, y: 8)
    }
}
