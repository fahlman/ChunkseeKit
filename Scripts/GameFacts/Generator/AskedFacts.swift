import ToolSupport

/// The facts that Swift works out by asking the game.
package func askedFacts(from game: Minecraft, currentVersion: Int) throws -> JSON.Object {
    ["worldBorder": .object(try borderFacts(asking: game, currentVersion: currentVersion))]
}
