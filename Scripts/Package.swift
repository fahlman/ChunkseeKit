// swift-tools-version: 6.4
import PackageDescription

// Release tools, in a package of their own: nothing that uses ChunkseeKit builds them, and a
// damaged generated file can't stop the tool that would replace it from building.
let package = Package(
    name: "ChunkseeKitScripts",
    platforms: [.macOS("27.3")],
    targets: [
        .target(name: "ToolSupport", path: "Support"),
        .target(name: "GameFacts", dependencies: ["ToolSupport"], path: "GameFacts/Generator"),
        .executableTarget(name: "regenerate-game-facts", dependencies: ["GameFacts", "ToolSupport"],
                          path: "GameFacts/Command"),
        .executableTarget(name: "collect-entity-types", dependencies: ["ToolSupport"], path: "EntityTypes/Collector"),
        // Plays the program that asks Minecraft, so that tests need no Java.
        .executableTarget(name: "conversation-stand-in", dependencies: ["ToolSupport"], path: "GameFacts/StandIn"),
        .testTarget(name: "GameFactsTests", dependencies: ["GameFacts", "ToolSupport", "conversation-stand-in"],
                    path: "GameFacts/Tests"),
    ],
    swiftLanguageModes: [.v6]
)
