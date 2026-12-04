import SwiftUI

extension EnvironmentValues {
    /// How much larger than on an iPhone the names, scores, buttons and cards are drawn. 1 on a phone.
    @Entry var chromeScale: CGFloat = 1
}

/// Enlarges everything around the board on an iPad-sized window, where iPhone-sized buttons and text would look
/// lost beside a board that has grown to fill the screen. Text grows by Dynamic Type steps on top of the player's
/// own setting; fixed sizes read `chromeScale`.
struct ChromeScale: ViewModifier {
    let factor: CGFloat
    @Environment(\.dynamicTypeSize) private var typeSize

    /// 1 for anything phone-sized, including a folding iPhone opened out and a narrow iPad window.
    static func factor(for size: CGSize) -> CGFloat {
        let short = min(size.width, size.height)
        return short < 700 ? 1 : min(short / 640, 1.4)
    }

    func body(content: Content) -> some View {
        let sizes = DynamicTypeSize.allCases
        let steps = Int(((factor - 1) / 0.13).rounded())
        let index = min((sizes.firstIndex(of: typeSize) ?? 3) + steps, sizes.count - 1)
        content
            .environment(\.chromeScale, factor)
            .dynamicTypeSize(sizes[index])
    }
}
