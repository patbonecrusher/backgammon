import SwiftUI

/// The buttons that lie on the board itself, in the strip between the points. The main action is filled with the
/// theme's accent colour; the others are dark, so they read on any board.
struct BoardButtonStyle: ButtonStyle {
    let accent: Color
    let height: CGFloat

    func makeBody(configuration: Configuration) -> some View { Face(configuration: configuration, accent: accent, height: height) }

    private struct Face: View {
        let configuration: Configuration
        let accent: Color
        let height: CGFloat
        @Environment(\.isProminent) private var prominent
        @Environment(\.isEnabled) private var enabled

        var body: some View {
            configuration.label
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, height * 0.32)
                .frame(minWidth: height, minHeight: height)
                .background(prominent ? AnyShapeStyle(accent) : AnyShapeStyle(.black.opacity(0.6)), in: .capsule)
                .foregroundStyle(prominent ? .black : .white)
                .shadow(color: .black.opacity(0.4), radius: 5, y: 3)
                .opacity(enabled ? (configuration.isPressed ? 0.7 : 1) : 0.45)
                .contentShape(.capsule)
        }
    }
}
