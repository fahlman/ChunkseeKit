import Testing
@testable import ChunkseeKit

/// Since 26.4, the game's fix chain leaves a full chunk part way through its biome upgrade:
/// MoveNoiseBiomesFix moves each section's 4×4×4 cells to `noise_biomes` and queues the biome
/// step to rerun when the world next loads the chunk (#217). Tests read that saved form as it is.
/// Check first that a proof shows exactly this state, so that a different one can't pass unseen.
/// Callers pass only full chunks without earlier retrogen.
func expectPendingBlockBiomes(_ output: NBT, _ context: Comment) throws {
    #expect(output["status"]?.string == "minecraft:noise_biomes" && output["Status"] == nil, context)
    let retrogen = try #require(output["retrogen"], context)
    #expect(retrogen["statuses_to_rerun"]?.list?.compactMap(\.string) == ["minecraft:biomes"], context)
    #expect(retrogen["target_status"]?.string.flatMap(Identifier.init) == Identifier("full"), context)
    #expect((output["sections"]?.list ?? []).allSatisfy { $0["biomes"] == nil }, context)
}
