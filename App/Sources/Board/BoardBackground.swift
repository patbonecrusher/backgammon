import SwiftUI

/// The board itself: frame, playing surfaces, points and tray. Checkers, dice and cube are drawn on top by `BoardView`.
struct BoardBackground: View, Equatable {
    let layout: BoardLayout
    let theme: BoardTheme

    /// Lets SwiftUI skip redrawing while checkers move over an unchanged board.
    nonisolated static func == (a: BoardBackground, b: BoardBackground) -> Bool {
        a.layout.size == b.layout.size && a.layout.mirrored == b.layout.mirrored && a.theme == b.theme
    }

    var body: some View {
        Canvas { context, size in
            let whole = CGRect(origin: .zero, size: size)
            let corner = layout.frame * 1.3
            let outline = Path(roundedRect: whole, cornerRadius: corner)

            // Frame, with a few streaks of grain and a bevel.
            context.fill(outline, with: .linearGradient(Gradient(colors: theme.frame), startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)))
            context.drawLayer { layer in
                layer.clip(to: outline)
                var seed: UInt32 = 7
                for _ in 0..<70 {
                    seed = seed &* 1_664_525 &+ 1_013_904_223
                    let y = CGFloat(seed >> 8 & 0xFFFF) / 65_535 * size.height
                    seed = seed &* 1_664_525 &+ 1_013_904_223
                    let x = CGFloat(seed >> 8 & 0xFFFF) / 65_535 * size.width
                    var streak = Path()
                    streak.move(to: CGPoint(x: x, y: y))
                    streak.addCurve(to: CGPoint(x: x + size.width * 0.35, y: y + 2), control1: CGPoint(x: x + size.width * 0.1, y: y - 2), control2: CGPoint(x: x + size.width * 0.25, y: y + 3))
                    layer.stroke(streak, with: .color(.black.opacity(0.07)), lineWidth: 0.8)
                }
            }
            context.stroke(Path(roundedRect: whole.insetBy(dx: 0.75, dy: 0.75), cornerRadius: corner), with: .color(.white.opacity(0.18)), lineWidth: 1.5)

            // Sunken surfaces.
            for rect in layout.fields + [layout.trayRect] {
                let path = Path(roundedRect: rect, cornerRadius: 3)
                context.fill(path, with: .linearGradient(Gradient(colors: theme.felt), startPoint: CGPoint(x: rect.midX, y: rect.minY), endPoint: CGPoint(x: rect.midX, y: rect.maxY)))
                context.drawLayer { layer in
                    layer.clip(to: path)
                    layer.addFilter(.blur(radius: 5))
                    layer.stroke(Path(roundedRect: rect.insetBy(dx: -3, dy: -3), cornerRadius: 3), with: .color(.black.opacity(0.55)), lineWidth: 9)
                }
                context.stroke(path, with: .color(.black.opacity(0.35)), lineWidth: 1)
            }

            // Points.
            for lane in 0..<24 {
                let corners = layout.triangle(lane)
                var triangle = Path()
                triangle.move(to: corners[0]); triangle.addLine(to: corners[1]); triangle.addLine(to: corners[2]); triangle.closeSubpath()
                let color = lane.isMultiple(of: 2) ? theme.pointB : theme.pointA
                context.fill(triangle, with: .linearGradient(Gradient(colors: [color, color.opacity(0.78)]), startPoint: corners[0], endPoint: corners[1]))
                context.stroke(triangle, with: .color(.black.opacity(0.18)), lineWidth: 0.5)
            }

            // A divider across the middle of the tray, and a hinge line down the bar.
            let tray = layout.trayRect
            context.fill(Path(CGRect(x: tray.minX, y: tray.midY - layout.frame / 2, width: tray.width, height: layout.frame).insetBy(dx: 0, dy: -layout.cubeSize * 0.62)),
                         with: .linearGradient(Gradient(colors: theme.frame), startPoint: CGPoint(x: tray.minX, y: tray.midY - 30), endPoint: CGPoint(x: tray.maxX, y: tray.midY + 30)))
            var hinge = Path()
            hinge.move(to: CGPoint(x: layout.barX, y: 0)); hinge.addLine(to: CGPoint(x: layout.barX, y: size.height))
            context.stroke(hinge, with: .color(.black.opacity(0.25)), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.5), radius: 14, y: 8)
        .accessibilityHidden(true)
    }
}
