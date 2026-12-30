import Foundation

extension Chunk {
    /// Saved ticks near a chunk, including pre-1.18 metadata under `Level`. This does not decode
    /// legacy terrain. Root metadata wins when an upgraded chunk retains a vestigial `Level`.
    public static func inhabitedTime(in nbt: NBT) -> Int? {
        SavedChunkFields(nbt).inhabitedTime
    }

    /// Entries a time-spent scan doesn't need: everything big, leaving `InhabitedTime`.
    public static let keysNotNeededForInhabitedTime: Set<String> =
        keysNotNeededForTerrain.union(["sections", "Heightmaps", "structures", "block_entities"])
}

extension Dimension {
    /// Ticks players have spent near each chunk of a region (`InhabitedTime`, which also drives
    /// regional difficulty): 1,024 values, index `localZ * 32 + localX`, 0 where a chunk is
    /// missing or unreadable.
    public func inhabitedTimes(regionX: Int, regionZ: Int) throws -> [Int] {
        try region(x: regionX, z: regionZ)?.inhabitedTimes() ?? [Int](repeating: 0, count: 1024)
    }
}

extension RegionFile {
    /// The same for this one terrain file.
    public func inhabitedTimes() throws -> [Int] {
        var times = [Int](repeating: 0, count: 1024)
        try forEachChunk(skipping: Chunk.keysNotNeededForInhabitedTime) { x, z, nbt in
            times[z * 32 + x] = Chunk.inhabitedTime(in: nbt) ?? 0
        }
        return times
    }
}
