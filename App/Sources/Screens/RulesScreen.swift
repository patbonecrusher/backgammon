import SwiftUI

/// A short guide to the game and to how this app plays it.
struct RulesScreen: View {
    @Environment(\.dismiss) private var dismiss

    private static let sections: [(title: LocalizedStringKey, text: LocalizedStringKey)] = [
        ("The aim", "Move all fifteen of your checkers round the board into your home board, the six points at the bottom on your home side, then bear them off. The first to bear off every checker wins the game."),
        ("Moving", "Roll two dice and move one checker for each number, or the same checker twice. A double is played four times. You move towards your home board; the computer moves the other way. A checker can land on any point that does not hold two or more opposing checkers. You must play both numbers if you can. If only one can be played, it must be the larger when there is a choice."),
        ("Hitting", "A single checker on a point is a blot. Land on an opposing blot and it goes to the bar. A checker on the bar must come back in on the far side of the board before its owner can move anything else."),
        ("Bearing off", "Once all your checkers are in your home board, each number bears off a checker from that point. A number higher than your furthest checker bears off the furthest one."),
        ("Scoring", "A game is worth 1 point. If the loser has not borne off a single checker it is a gammon, worth 2. If the loser also has a checker on the bar or in the winner's home board it is a backgammon, worth 3."),
        ("The doubling cube", "Before rolling, the side on roll may double the stake. The opponent either drops, losing the current stake, or takes and plays on for twice as much. Whoever takes owns the cube, and only the owner can double next."),
        ("Matches", "A match is played to a number of points. In the first game after either side gets within one point of winning, nobody may double. This is the Crawford rule."),
        ("How to move", "Tap a checker to see where it can go, then tap a marker. Or drag the checker there. Undo takes back a move, and Done ends your turn."),
    ]

    var body: some View {
        NavigationStack {
            List(Self.sections.indices, id: \.self) { index in
                let section = Self.sections[index]
                VStack(alignment: .leading, spacing: 6) {
                    Text(section.title).font(.headline)
                    Text(section.text).font(.subheadline).foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }
            .navigationTitle("Rules")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .preferredColorScheme(.dark)
    }
}
