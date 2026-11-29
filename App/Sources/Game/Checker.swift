import BackgammonCore

/// Where a checker sits on screen. Points are numbered from the player's seat: 0 is the player's ace point.
enum Spot: Hashable {
    case point(Int)
    case bar
    case off

    /// The spot for one of a side's own lanes (see `Board`).
    init(lane: Int, of side: Side) {
        switch lane {
        case Board.bar: self = .bar
        case Step.off: self = .off
        default: self = .point(side == .white ? lane : 23 - lane)
        }
    }
}

/// One of the thirty checkers, tracked individually so it can be animated from place to place.
struct Checker: Identifiable, Equatable {
    let id: Int
    let side: Side
    var spot: Spot
    /// Position in the stack on its spot, 0 at the base.
    var index: Int

    /// Side, spot and height as one sortable value, for comparing two layouts whatever their ids.
    var place: Int {
        let location: Int = switch spot {
        case .point(let lane): lane
        case .bar: 24
        case .off: 25
        }
        return side.rawValue * 10_000 + location * 100 + index
    }

    /// Checkers laid out to match a position. Ids are handed out in a fixed order, so laying out a new game slides
    /// the old checkers back to their starting points.
    static func layout(for board: Board) -> [Checker] {
        var out: [Checker] = []
        for side in Side.allCases {
            var id = side == .white ? 0 : 15
            func place(_ spot: Spot, _ count: Int) {
                for index in 0..<count { out.append(Checker(id: id, side: side, spot: spot, index: index)); id += 1 }
            }
            for lane in 0..<24 { place(Spot(lane: lane, of: side), board[side, lane]) }
            place(.bar, board.bar(side))
            place(.off, board.off(side))
        }
        return out
    }
}
