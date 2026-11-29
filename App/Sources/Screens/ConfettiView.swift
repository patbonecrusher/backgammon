import SwiftUI

/// Paper falling from the top of the screen for a few seconds.
struct ConfettiView: View {
    let colors: [Color]
    @State private var start = Date.now

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSince(start)
                guard t < 6 else { return }
                for i in 0..<90 {
                    // Each piece gets fixed pseudo-random traits from its index.
                    let a = Double((i * 7919) % 1000) / 1000, b = Double((i * 104_729) % 1000) / 1000, c = Double((i * 1_299_709) % 1000) / 1000
                    let fall = t - a * 1.6
                    guard fall > 0 else { continue }
                    let x = (b + sin(fall * (1 + c * 2) + a * 6) * 0.04) * size.width
                    let y = -20 + fall * (0.22 + c * 0.25) * size.height
                    guard y < size.height + 20 else { continue }
                    var piece = context
                    piece.translateBy(x: x, y: y)
                    piece.rotate(by: .radians(fall * (2 + b * 5)))
                    piece.opacity = min(1, (6 - t) / 1.5)
                    piece.fill(Path(CGRect(x: -4, y: -6, width: 8, height: 12 * abs(cos(fall * (3 + a * 4))) + 2)), with: .color(colors[i % colors.count]))
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
