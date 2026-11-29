// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Backgammon",
    platforms: [.macOS("15.0"), .iOS("18.0")],
    products: [
        // Rules, match scoring and the bot. Used by the iPhone app, which is built from App/project.yml.
        .library(name: "BackgammonCore", targets: ["BackgammonCore"]),
    ],
    targets: [
        .target(name: "BackgammonCore", path: "Sources/BackgammonCore", resources: [.copy("Resources/net.bin")]),
        // Trains the bot's neural network by self-play and writes Resources/net.bin.
        .executableTarget(name: "Train", dependencies: ["BackgammonCore"], path: "Tools/Train"),
        .executableTarget(name: "MakeIcon", path: "Tools/MakeIcon"),
        .testTarget(name: "BackgammonCoreTests", dependencies: ["BackgammonCore"], path: "Tests/BackgammonCoreTests"),
    ]
)
