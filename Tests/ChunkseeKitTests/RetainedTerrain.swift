import Testing
@testable import ChunkseeKit

/// Since 26.4, the game's fix chain leaves a full chunk part way through its biome upgrade:
/// MoveNoiseBiomesFix moves each section's 4×4×4 cells to `noise_biomes` and queues the biome
/// step to rerun when the world next loads the chunk (#217). Kit reads the saved cells and
/// status, so tests compare them with the cells the game kept, in the cell layout it kept them
/// in, and the status it will finish at, after checking that it queued exactly that work.
/// Callers pass only full chunks without earlier retrogen, so each one must show this state.
func retainedTerrain(_ output: NBT, _ context: Comment) throws -> NBT {
    var root = try #require(output.compound, context)
    let retrogen = try #require(root.removeValue(forKey: "retrogen")?.compound, context)
    let status = root.removeValue(forKey: "status")
    #expect(status?.string == "minecraft:noise_biomes", context)
    #expect(retrogen["statuses_to_rerun"]?.list?.compactMap(\.string) == ["minecraft:biomes"], context)
    root["Status"] = try #require(retrogen["target_status"], context)
    root["sections"] = .list(try (root["sections"]?.list ?? []).map { section in
        var fields = try #require(section.compound, context)
        #expect(fields["biomes"] == nil, context)
        fields["biomes"] = fields.removeValue(forKey: "noise_biomes")
        return .compound(fields)
    })
    return .compound(root)
}
