# Releasing Backgammon

App Store name *Crawford Backgammon*, bundle ID `com.patlaplante.Backgammon`. Personal settings (`TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID`) come from
`~/.config/mac-app-kit/defaults.env` or `./.release.env` (git-ignored). The API key is read from
`~/.appstoreconnect/private_keys/AuthKey_<id>.p8`.

## One-time setup

1. App Store Connect → Apps → + → New App: platform iOS, bundle ID `com.patlaplante.Backgammon`, and a name nobody
   else is using ("Backgammon" on its own is taken). The App Store Connect API cannot create the app record.
2. App Privacy → Get Started → "Data Not Collected" → **Publish**. This has no public API either.

## Each release

```sh
# bump MARKETING_VERSION and CURRENT_PROJECT_VERSION in App/project.yml, then:
Tools/release.sh              # archive, export and upload the build to App Store Connect
Tools/asc.py all              # listing text (Marketing/listing.json), screenshots, price, review contact, build
Tools/asc.py submit           # send it to App Review
```

`Tools/release.sh --no-upload` stops after exporting `build/Backgammon.ipa`.

## Screenshots

```sh
Tools/screenshots.sh          # builds for the simulator and writes Marketing/screenshot-*.png
```

It launches the prepared positions (`-demo midgame` and so on) on an iPhone Pro Max simulator, which gives the
6.9-inch size App Store Connect asks for.

`Tools/screenshots.sh --ipad` and `--duo` do the same on a 13-inch iPad and on the outside of a folded iPhone Duo,
writing `Marketing/ipad-*.png` and `duo-*.png`; upload them with `Tools/asc.py screenshots --ipad` or `--duo`.

To check layouts by eye in both orientations (the command line cannot rotate a simulator), run the layout tour,
which saves a picture of every screen:

```sh
TEST_RUNNER_TOUR_DIR=/tmp/tour xcodebuild -project App/Backgammon.xcodeproj -scheme Backgammon \
    -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M5)' test -only-testing:BackgammonUITests/LayoutTour
```

## Icon

```sh
swift run MakeIcon App/Assets.xcassets/AppIcon.appiconset/AppIcon.png
```
