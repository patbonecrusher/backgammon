import SwiftUI

struct SettingsScreen: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            Form {
                Section("Board") {
                    ScrollView(.horizontal) {
                        HStack(spacing: 12) {
                            ForEach(BoardTheme.all) { theme in
                                Button { settings.themeID = theme.id } label: { ThemeSwatch(theme: theme, selected: theme.id == settings.themeID) }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("\(theme.localizedName) board")
                                    .accessibilityAddTraits(theme.id == settings.themeID ? .isSelected : [])
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .scrollIndicators(.hidden)
                    Picker("Your checkers", selection: $settings.playDark) {
                        Text("Light").tag(false)
                        Text("Dark").tag(true)
                    }
                    Picker("Your home board", selection: $settings.homeOnLeft) {
                        Text("Right").tag(false)
                        Text("Left").tag(true)
                    }
                }
                Section {
                    Toggle("Show pip counts", isOn: $settings.showPips)
                    Toggle("Highlight movable checkers", isOn: $settings.showMovable)
                    Toggle("End turn automatically", isOn: $settings.autoFinish)
                } header: {
                    Text("Gameplay")
                } footer: {
                    Text("When off, you tap Done after moving, so you can still undo.")
                }
                Section("Feedback") {
                    Toggle("Sound", isOn: $settings.soundOn)
                    Toggle("Haptics", isOn: $settings.hapticsOn)
                }
                Section("About") {
                    LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                    Link("Source code on GitHub", destination: URL(string: "https://github.com/patbonecrusher/backgammon")!)
                    Link("Privacy policy", destination: URL(string: "https://patbonecrusher.github.io/backgammon/privacy.html")!)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .preferredColorScheme(.dark)
    }
}

/// A small picture of a theme: two points and two checkers on its felt.
private struct ThemeSwatch: View {
    let theme: BoardTheme
    let selected: Bool

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: 10).fill(LinearGradient(colors: theme.frame, startPoint: .topLeading, endPoint: .bottomTrailing))
                RoundedRectangle(cornerRadius: 5).fill(LinearGradient(colors: theme.felt, startPoint: .top, endPoint: .bottom)).padding(6)
                HStack(spacing: 6) {
                    CheckerView(colors: theme.light, size: CGSize(width: 24, height: 24))
                    CheckerView(colors: theme.dark, size: CGSize(width: 24, height: 24))
                }
                HStack(spacing: 30) {
                    Capsule().fill(theme.pointA).frame(width: 6, height: 44)
                    Capsule().fill(theme.pointB).frame(width: 6, height: 44)
                }
                .zIndex(-1)
            }
            .frame(width: 92, height: 68)
            .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(selected ? theme.accent : .clear, lineWidth: 3) }
            Text(theme.localizedName).font(.caption).foregroundStyle(selected ? .primary : .secondary)
        }
    }
}
