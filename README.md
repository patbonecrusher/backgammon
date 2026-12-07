# Crawford Backgammon

A native iPhone and iPad backgammon game ([on the App Store](https://apps.apple.com/app/id6840659729) as *Crawford Backgammon*): play matches for points against a computer opponent with five levels, on a board
that looks good in portrait and landscape.

**Completely free, with no ads, no in-app purchases and no account.** No tracking or network access either.
Swift and SwiftUI, no third-party code. MIT licensed.

## Features

- **Match play.** Play to 1, 3, 5, 7, 9, 11 or 15 points. Gammons count double and backgammons triple.
- **Doubling cube**, with the Crawford rule. The computer doubles, takes and drops according to the match score.
- **Five levels.** Beginner and Casual make mistakes on purpose. Intermediate plays what the neural network likes
  best. Advanced looks one roll ahead and Expert two.
- **A bot that learned by playing itself.** The network was trained from nothing over 16 million games of self-play
  (temporal-difference learning, as in TD-Gammon). The trainer is in this repository; a full run takes about half an
  hour on a laptop.
- **Honest dice.** Both sides roll from the system random number generator, and the Statistics screen shows what each
  side has been given.
- **Tap or drag** to move, with legal destinations marked, undo, and an optional hint.
- **Four board themes**, either checker colour, home board on either side, synthesised sound, haptics.
- **The match is saved** after every move and picked up again when the app reopens.
- **VoiceOver** can read and play the board point by point.

## Build

Needs Xcode 16 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
App/generate.sh                 # writes App/Local.xcconfig (signing team, git-ignored) and the .xcodeproj
open App/Backgammon.xcodeproj   # choose a simulator or your iPhone and Run
swift test                      # rules, match scoring and bot tests, on the Mac
xcodebuild -project App/Backgammon.xcodeproj -scheme Backgammon \
    -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' test   # plays a turn by touch in the simulator
```

App Store builds: see [RELEASING.md](RELEASING.md).

## Languages

English, Canadian English, Spanish, French and Canadian French. All the text is in
`App/Sources/Localizable.xcstrings`, keyed by the English. To add a language, open that file in Xcode and add it
there; to preview one, launch with `-AppleLanguages "(fr)"`.

## Layout

| Path | Purpose |
| --- | --- |
| `Sources/BackgammonCore/` | Platform-neutral core: board, legal moves, match and cube rules, the network and the bot |
| `Sources/BackgammonCore/Resources/net.bin` | The trained network (about 100 KB) |
| `App/` | The iPhone and iPad app: `project.yml`, `Sources/` (game model, board views, screens), assets |
| `Tests/BackgammonCoreTests/` | Unit tests (`swift test`) |
| `App/UITests/` | A UI test that taps, drags, undoes and finishes a turn |
| `Tools/Train` | Self-play trainer that produces `net.bin` |
| `Tools/MakeIcon` | Draws the app icon |
| `Tools/asc.py` | App Store Connect listing automation |
| `Marketing/` | Screenshots, listing text, review notes |
| `docs/` | GitHub Pages site (landing page and privacy policy) |

## Training the bot

```sh
swift run -c release -Xswiftc -Ounchecked Train --games 16000000 --hidden 128 --rate 0.1 --final-rate 0.01 \
    --out Sources/BackgammonCore/Resources/net.bin
```

The trainer plays games against itself on every core and, after each move, nudges the network's estimate for the
position before the roll towards its estimate for the position after it. Every few minutes it prints how the network
does against a simple hand-written player and which opening moves it has settled on.

## Launch arguments

For screenshots and testing:

- `-demo midgame`, `-demo double` or `-demo bearoff` opens a prepared position.
- `-demoSelect 12` picks up the checker on that point (numbered from 0).
- `-demoFrozen YES` removes the pauses between moves.
- `-demoLandscape YES` turns the screen sideways.
- `-demoAutoplay YES` lets the computer play both sides of a new match.
- Any setting can be given the same way, for example `-theme midnight -matchLength 3 -level 4`.

## Licence

MIT. See [LICENSE](LICENSE).
