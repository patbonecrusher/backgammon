import SwiftUI

struct DieView: View {
    let value: Int
    let size: CGFloat
    /// Body colours top to bottom, and the colour of the pips.
    let colors: [Color]
    let pips: Color

    /// Pip positions on a 3 by 3 grid, by face.
    private static let faces: [[(Int, Int)]] = [
        [], [(1, 1)], [(0, 0), (2, 2)], [(0, 0), (1, 1), (2, 2)], [(0, 0), (2, 0), (0, 2), (2, 2)],
        [(0, 0), (2, 0), (1, 1), (0, 2), (2, 2)], [(0, 0), (2, 0), (0, 1), (2, 1), (0, 2), (2, 2)],
    ]

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.2)
            .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay { RoundedRectangle(cornerRadius: size * 0.2).strokeBorder(LinearGradient(colors: [.white.opacity(0.5), .black.opacity(0.3)], startPoint: .top, endPoint: .bottom), lineWidth: 1) }
            .overlay {
                Canvas { context, canvas in
                    let step = canvas.width * 0.27, radius = canvas.width * 0.095
                    for (column, row) in Self.faces[min(max(value, 0), 6)] {
                        let center = CGPoint(x: canvas.width / 2 + CGFloat(column - 1) * step, y: canvas.height / 2 + CGFloat(row - 1) * step)
                        context.fill(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)), with: .color(pips))
                    }
                }
            }
            .frame(width: size, height: size)
            .shadow(color: .black.opacity(0.45), radius: 3, y: 2)
            .accessibilityHidden(true)
    }
}
