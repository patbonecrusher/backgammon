import BackgammonCore
import SwiftUI

/// The player's record against each level, and what the dice have given both sides.
struct StatsScreen: View {
    @Environment(StatsStore.self) private var stats
    @Environment(\.dismiss) private var dismiss
    @State private var confirmingReset = false

    var body: some View {
        NavigationStack {
            List {
                if stats.isEmpty {
                    ContentUnavailableView("No games yet", systemImage: "chart.bar", description: Text("Your results against each level will appear here."))
                } else {
                    ForEach(Level.allCases) { level in
                        let record = stats.record(for: level)
                        if record.gamesWon + record.gamesLost > 0 {
                            Section(level.localizedName) {
                                LabeledContent("Matches", value: String(localized: "\(record.matchesWon) won, \(record.matchesLost) lost"))
                                LabeledContent("Games", value: String(localized: "\(record.gamesWon) won, \(record.gamesLost) lost"))
                                LabeledContent("Gammons", value: String(localized: "\(record.gammonsWon) won, \(record.gammonsLost) lost"))
                                LabeledContent("Points", value: String(localized: "\(record.pointsWon) for, \(record.pointsLost) against"))
                            }
                        }
                    }
                    Section {
                        diceRow("You", stats.playerDice)
                        diceRow("Computer", stats.computerDice)
                    } header: {
                        Text("Dice")
                    } footer: {
                        Text("Both sides' dice come from the same system random number generator, and the computer never sees a roll in advance. Over many rolls the average is 8.17 pips and one roll in six is a double.")
                    }
                    Section { Button("Reset Statistics", role: .destructive) { confirmingReset = true } }
                }
            }
            .navigationTitle("Statistics")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .confirmationDialog("Erase all statistics?", isPresented: $confirmingReset, titleVisibility: .visible) {
                Button("Reset Statistics", role: .destructive, action: stats.reset)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func diceRow(_ name: LocalizedStringKey, _ record: DiceRecord) -> some View {
        LabeledContent(name) {
            VStack(alignment: .trailing) {
                Text("\(record.rolls) rolls, \(record.averagePips.formatted(.number.precision(.fractionLength(2)))) pips on average")
                Text("\(record.doubleShare.formatted(.percent.precision(.fractionLength(1)))) doubles").foregroundStyle(.secondary)
            }
            .font(.footnote)
        }
    }
}
