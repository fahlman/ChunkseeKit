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
        .testTarget(name: "GameFactsTests", dependencies: ["GameFacts", "ToolSupport"], path: "GameFacts/Tests"),
    ],
    swiftLanguageModes: [.v6]
)
