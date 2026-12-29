import BackgammonCore
import SwiftUI

/// One side's name, match score and pip count.
struct PlayerBadge: View {
    let model: GameModel
    let side: Side
    /// Stack the parts vertically, for the narrow columns beside a landscape board.
    var stacked = false

    @Environment(AppSettings.self) private var settings
    @Environment(\.chromeScale) private var k

    private var isPlayer: Bool { side == GameModel.player }
    /// The height of the line that names the computer's level.
    @ScaledMetric(relativeTo: .caption2) private var levelLine: CGFloat = 13
    private var isActive: Bool {
        switch model.match.phase {
        case .rollOrDouble(let mover), .moving(let mover, _, _): mover == side
        case .doubleOffered(let by): by != side
        default: false
        }
    }

    var body: some View {
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            HStack(spacing: 8) {
                CheckerView(colors: isPlayer != settings.playDark ? settings.theme.light : settings.theme.dark, size: CGSize(width: 22 * k, height: 22 * k))
                VStack(alignment: .leading, spacing: 0) {
                    Text(isPlayer ? "You" : "Computer").font(.subheadline.weight(.semibold)).lineLimit(1).fixedSize()
                    if !isPlayer {
                        Text(model.level.localizedName).font(.caption2).foregroundStyle(.secondary).lineLimit(1).fixedSize()
                    }
                }
            }
            if !stacked { Spacer(minLength: 0) }
            if settings.showPips {
                Text("\(model.pips(side)) pips")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
                    .animation(.smooth, value: model.pips(side))
            }
            Text("\(model.match.score(side))")
                .font(.title2.weight(.bold).monospacedDigit())
                .contentTransition(.numericText())
                .frame(minWidth: 36 * k, minHeight: 32 * k)
                .background(.white.opacity(0.12), in: .rect(cornerRadius: 8))
                .accessibilityLabel("\(model.match.score(side)) points")
        }
        .padding(.horizontal, (stacked ? 8 : 12) * k)
        .padding(.vertical, 7 * k)
        // In a column, both badges are as wide as the column, and as tall as each other: the player's has no
        // second line under the name, so it is given the height of one.
        .padding(.vertical, stacked && isPlayer ? levelLine / 2 : 0)
        .frame(maxWidth: stacked ? .infinity : nil)
        .background(.white.opacity(isActive ? 0.13 : 0.05), in: .rect(cornerRadius: 14))
        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(settings.theme.accent.opacity(isActive ? 0.9 : 0), lineWidth: 1.5) }
        .animation(.smooth(duration: 0.25), value: isActive)
        .accessibilityElement(children: .combine)
    }
}
