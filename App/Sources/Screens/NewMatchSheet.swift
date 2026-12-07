import BackgammonCore
import SwiftUI

/// Choosing the opponent's level and how many points to play to.
struct NewMatchSheet: View {
    let start: () -> Void

    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss

    private static let lengths = [1, 3, 5, 7, 9, 11, 15]

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            Form {
                Section("Opponent") {
                    Picker("Level", selection: $settings.level) {
                        ForEach(Level.allCases) { level in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(level.localizedName)
                                Text(level.localizedBlurb).font(.caption).foregroundStyle(.secondary)
                            }
                            .tag(level)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
                Section {
                    Picker("Play to", selection: $settings.matchLength) {
                        ForEach(Self.lengths, id: \.self) { length in
                            Text(length == 1 ? "1 point" : "\(length) points").tag(length)
                        }
                    }
                    Toggle("Doubling cube", isOn: $settings.cubeEnabled).disabled(settings.matchLength == 1)
                } header: {
                    Text("Match")
                } footer: {
                    Text("A game is worth 1 point, a gammon 2 and a backgammon 3, times the doubling cube. The first to reach the target wins the match. The Crawford rule applies.")
                }
            }
            .navigationTitle("New Match")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Play") {
                        dismiss()
                        start()
                    }
                    .bold()
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
