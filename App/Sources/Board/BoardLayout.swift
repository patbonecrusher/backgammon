import BackgammonCore
import SwiftUI

/// The geometry of the board for a given size: where points, bar, tray, checkers, dice and cube go.
///
/// From left to right: frame, six points, bar, six points, frame, bear-off tray, frame. The player's home board is
/// bottom right, or bottom left when `mirrored`.
struct BoardLayout {
    let size: CGSize
    let mirrored: Bool
    /// Width of one point.
    let point: CGFloat
    let frame: CGFloat
    let bar: CGFloat
    let tray: CGFloat
    /// Length of a point, base to tip.
    let pointLength: CGFloat
    /// Diameter of a checker.
    let checker: CGFloat

    init(size: CGSize, mirrored: Bool) {
        self.size = size
        self.mirrored = mirrored
        point = size.width / 14.95
        frame = point * 0.3
        bar = point * 0.9
        tray = point * 1.15
        pointLength = (size.height - 2 * frame) * 0.43
        checker = min(point * 0.94, pointLength / 5)
    }

    private func flip(_ x: CGFloat) -> CGFloat { mirrored ? size.width - x : x }
    private func flip(_ rect: CGRect) -> CGRect { mirrored ? CGRect(x: size.width - rect.maxX, y: rect.minY, width: rect.width, height: rect.height) : rect }

    private func column(_ lane: Int) -> Int { lane < 12 ? 11 - lane : lane - 12 }
    func isTop(_ lane: Int) -> Bool { lane >= 12 }

    private func columnX(_ column: Int) -> CGFloat { frame + point * (CGFloat(column) + 0.5) + (column >= 6 ? bar : 0) }
    func x(lane: Int) -> CGFloat { flip(columnX(column(lane))) }
    var barX: CGFloat { flip(frame + 6 * point + bar / 2) }
    var trayX: CGFloat { flip(frame + 12 * point + bar + frame + tray / 2) }

    /// The two playing surfaces, left and right of the bar.
    var fields: [CGRect] {
        [CGRect(x: frame, y: frame, width: 6 * point, height: size.height - 2 * frame),
         CGRect(x: frame + 6 * point + bar, y: frame, width: 6 * point, height: size.height - 2 * frame)].map(flip)
    }

    var trayRect: CGRect { flip(CGRect(x: frame + 12 * point + bar + frame, y: frame, width: tray, height: size.height - 2 * frame)) }

    /// The triangle of a point, as base-left, tip, base-right.
    func triangle(_ lane: Int) -> [CGPoint] {
        let x = x(lane: lane), top = isTop(lane)
        let base = top ? frame : size.height - frame
        let tip = top ? frame + pointLength : size.height - frame - pointLength
        return [CGPoint(x: x - point / 2, y: base), CGPoint(x: x, y: tip), CGPoint(x: x + point / 2, y: base)]
    }

    /// The area that counts as a tap on a lane, the bar (`Board.bar`) or the tray (`Step.off`).
    func hitRect(_ lane: Int) -> CGRect {
        switch lane {
        case Board.bar: CGRect(x: barX - bar / 2, y: frame, width: bar, height: size.height - 2 * frame)
        case Step.off: trayRect.insetBy(dx: -frame, dy: 0)
        default: CGRect(x: x(lane: lane) - point / 2, y: isTop(lane) ? 0 : size.height / 2, width: point, height: size.height / 2)
        }
    }

    /// The lane among `candidates` whose tap area is nearest to a location, if it is within `reach` of it.
    /// Fingers are imprecise, so touches are matched to the nearest place that makes sense rather than to an exact spot.
    func nearestLane(to location: CGPoint, among candidates: some Sequence<Int>, reach: CGFloat) -> Int? {
        var best: Int?
        var bestDistance = CGFloat.infinity
        for lane in candidates {
            let rect = hitRect(lane)
            let dx = max(rect.minX - location.x, 0, location.x - rect.maxX), dy = max(rect.minY - location.y, 0, location.y - rect.maxY)
            let distance = hypot(dx, dy)
            if distance <= reach && distance < bestDistance { best = lane; bestDistance = distance }
        }
        return best
    }

    /// Slabs in the tray: a borne-off checker seen edge on.
    var slab: CGSize { CGSize(width: tray * 0.82, height: min(checker * 0.3, pointLength / 15)) }

    func checkerSize(_ spot: Spot) -> CGSize { spot == .off ? slab : CGSize(width: checker, height: checker) }

    /// The centre of the checker at `index` in a stack of `count` on a spot.
    func center(_ spot: Spot, side: Side, index: Int, count: Int) -> CGPoint {
        let i = CGFloat(index)
        switch spot {
        case .point(let lane):
            // Tall stacks overlap so they stay on their point.
            let gap = min(checker, (pointLength - checker) / CGFloat(max(count - 1, 1)))
            let y = isTop(lane) ? frame + checker / 2 + i * gap : size.height - frame - checker / 2 - i * gap
            return CGPoint(x: x(lane: lane), y: y)
        case .bar:
            let offset = checker * 0.8 + i * checker * 0.55
            return CGPoint(x: barX, y: size.height / 2 + (side == .white ? -offset : offset))
        case .off:
            let offset = slab.height / 2 + i * slab.height
            return CGPoint(x: trayX, y: side == .white ? size.height - frame - offset : frame + offset)
        }
    }

    var dieSize: CGFloat { min(point * 1.05, 44) }

    /// The centre of die `index` of `count`. The player's dice sit in the half with the player's home board.
    func dieCenter(_ index: Int, of count: Int, side: Side) -> CGPoint {
        let field = fields[(side == .white) != mirrored ? 1 : 0]
        let spacing = dieSize * (count > 2 ? 1.12 : 1.3)
        return CGPoint(x: field.midX + (CGFloat(index) - CGFloat(count - 1) / 2) * spacing, y: size.height / 2)
    }

    /// The half of the board a side's dice are not in, where the buttons for its turn go when they lie on the board.
    func actionField(side: Side) -> CGRect { fields[(side == .white) != mirrored ? 0 : 1] }

    /// The height of the strip between the tips of the points.
    var midStrip: CGFloat { size.height - 2 * frame - 2 * pointLength }

    var cubeSize: CGFloat { point * 0.98 }

    /// The cube sits beside the tray until someone owns it, then at that side's end of the bar.
    func cubeCenter(owner: Side?) -> CGPoint {
        switch owner {
        case nil: CGPoint(x: trayX, y: size.height / 2)
        case .white: CGPoint(x: barX, y: size.height - frame - cubeSize / 2 - 3)
        case .black: CGPoint(x: barX, y: frame + cubeSize / 2 + 3)
        }
    }
}
