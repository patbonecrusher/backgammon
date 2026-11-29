import BackgammonCore
import Observation
import SwiftUI

/// The player's preferences, kept in UserDefaults.
@MainActor @Observable
final class AppSettings {
    var themeID: String { didSet { defaults.set(themeID, forKey: "theme") } }
    var soundOn: Bool { didSet { defaults.set(soundOn, forKey: "sound") } }
    var hapticsOn: Bool { didSet { defaults.set(hapticsOn, forKey: "haptics") } }
    /// End the turn as soon as every die is played, without waiting for Done.
    var autoFinish: Bool { didSet { defaults.set(autoFinish, forKey: "autoFinish") } }
    var showPips: Bool { didSet { defaults.set(showPips, forKey: "showPips") } }
    /// Ring the checkers that can move.
    var showMovable: Bool { didSet { defaults.set(showMovable, forKey: "showMovable") } }
    /// Put the player's home board on the left instead of the right.
    var homeOnLeft: Bool { didSet { defaults.set(homeOnLeft, forKey: "homeOnLeft") } }
    /// Play the dark checkers instead of the light ones.
    var playDark: Bool { didSet { defaults.set(playDark, forKey: "playDark") } }

    var level: Level { didSet { defaults.set(level.rawValue, forKey: "level") } }
    var matchLength: Int { didSet { defaults.set(matchLength, forKey: "matchLength") } }
    var cubeEnabled: Bool { didSet { defaults.set(cubeEnabled, forKey: "cube") } }

    var theme: BoardTheme { BoardTheme.all.first { $0.id == themeID } ?? BoardTheme.all[0] }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: ["theme": BoardTheme.all[0].id, "sound": true, "haptics": true, "showPips": true, "showMovable": true,
                                     "level": Level.casual.rawValue, "matchLength": 5, "cube": true])
        themeID = defaults.string(forKey: "theme") ?? BoardTheme.all[0].id
        soundOn = defaults.bool(forKey: "sound")
        hapticsOn = defaults.bool(forKey: "haptics")
        autoFinish = defaults.bool(forKey: "autoFinish")
        showPips = defaults.bool(forKey: "showPips")
        showMovable = defaults.bool(forKey: "showMovable")
        homeOnLeft = defaults.bool(forKey: "homeOnLeft")
        playDark = defaults.bool(forKey: "playDark")
        level = Level(rawValue: defaults.integer(forKey: "level")) ?? .casual
        matchLength = defaults.integer(forKey: "matchLength")
        cubeEnabled = defaults.bool(forKey: "cube")
    }
}
