import BackgammonCore
import Foundation

// The rules package speaks English only; the app translates what it shows. The English text is the key in
// Localizable.xcstrings.

extension Level {
    var localizedName: String { String(localized: String.LocalizationValue(name)) }
    var localizedBlurb: String { String(localized: String.LocalizationValue(blurb)) }
}

extension BoardTheme {
    var localizedName: String { String(localized: String.LocalizationValue(name)) }
}

enum Phrase {
    /// "1 point" or "3 points".
    static func points(_ count: Int) -> String {
        count == 1 ? String(localized: "1 point") : String(localized: "\(count) points")
    }
}
