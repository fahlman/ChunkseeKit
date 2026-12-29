import ChunkseeKitTestSupport
import Foundation
import Testing
@testable import ChunkseeKit

/// Chunks that Minecraft has upgraded but not loaded since: their terrain is as finished as it was,
/// but the saved status is back at an earlier step, and since 26.4 the biome cells are in `noise_biomes`.
@Suite struct PendingBlockBiomesTests {
    private let air: NBT = .compound(["Name": .string("minecraft:air")])
    private let ore: NBT = .compound(["Name": .string("minecraft:diamond_ore")])

    /// One section whose lowest layer is ore, with cells alternating between two biomes.
    private func section(blockBiomes: String? = nil) throws -> NBT {
        var fields = try #require(Fixtures.section(y: 0, palette: [air, ore], indices: (0..<4096).map { $0 < 256 ? 1 : 0 },
            biomes: ["minecraft:desert", "minecraft:swamp"], biomeIndices: (0..<64).map { $0 % 2 }).compound)
        fields["noise_biomes"] = fields.removeValue(forKey: "biomes")
        if let blockBiomes { fields["biomes"] = .compound(["palette": .list([.string(blockBiomes)])]) }
        return .compound(fields)
    }

    private func chunk(x: Int = 0, status: String, target: String?, sections: [NBT]) -> NBT {
        var extra: [String: NBT] = [
            "status": .string(status), "InhabitedTime": .long(40),
            "structures": .compound(["starts": .compound(["minecraft:igloo": .compound([
                "id": .string("minecraft:igloo"), "ChunkX": .int(Int32(x)), "ChunkZ": .int(0),
                "Children": .list([.compound(["id": .string("minecraft:iglu"),
                                              "BB": .intArray([Int32(x) * 16, 0, 0, Int32(x) * 16 + 6, 4, 7])])]),
            ])])]),
        ]
        if let target {
            extra["retrogen"] = .compound(["target_status": .string(target),
                                           "statuses_to_rerun": .list([.string("minecraft:biomes")])])
        }
        return Fixtures.chunk(x: x, z: 0, sections: sections, extra: extra)
    }

    /// The game takes the later of the saved status and the retrogen target.
    @Test(arguments: [
        ("minecraft:noise_biomes", "minecraft:full", true), ("noise_biomes", "full", true),
        ("minecraft:features", "minecraft:full", true), ("minecraft:full", "minecraft:spawn", true),
        ("minecraft:full", nil, true), ("minecraft:noise_biomes", nil, false),
        ("minecraft:noise_biomes", "minecraft:spawn", false), ("minecraft:empty", "minecraft:features", false),
        ("minecraft:noise_biomes", "example:full", false),
    ] as [(String, String?, Bool)])
    func aChunkIsAsFinishedAsItsLaterStatus(status: String, target: String?, finished: Bool) throws {
        let read = try Chunk(nbt: chunk(status: status, target: target, sections: []))
        #expect(read.isFullyGenerated == finished)
        #expect(read.status == status)
    }

    /// A finished Overworld chunk from before 1.18 is recorded as `heightmaps`, now `spawn`, and never as
    /// `full`. Only a record for the part below Y 0 has that meaning, and each format has its own key.
    @Test(arguments: [
        ("Status", "below_zero_retrogen", nil, "heightmaps", true), ("Status", "below_zero_retrogen", nil, "minecraft:spawn", true),
        ("Status", "below_zero_retrogen", nil, "minecraft:features", false), ("Status", "retrogen", true, "minecraft:spawn", false),
        ("status", "retrogen", true, "minecraft:spawn", true), ("status", "retrogen", true, "minecraft:light", false),
        ("status", "retrogen", false, "minecraft:spawn", false), ("status", "retrogen", nil, "minecraft:spawn", false),
        ("status", "below_zero_retrogen", true, "minecraft:spawn", false),
    ] as [(String, String, Bool?, String, Bool)])
    func aChunkWaitingForItsPartBelowZeroIsFinished(statusKey: String, key: String, belowZero: Bool?, target: String,
                                                    finished: Bool) throws {
        var record: [String: NBT] = ["target_status": .string(target)]
        if let belowZero { record["has_below_zero_retrogen"] = .byte(belowZero ? 1 : 0) }
        for step in ["minecraft:empty", "minecraft:noise_biomes", "minecraft:features"] {
            let read = try Chunk(nbt: Fixtures.chunk(x: 0, z: 0, statusKey: statusKey, sections: [],
                                                     extra: [statusKey: .string(step), key: .compound(record)]))
            #expect(read.isFullyGenerated == finished, "\(step)")
        }
    }

    /// Beside `noise_biomes`, a chunk still waiting for its biome step can hold a `biomes` of the
    /// game's default biome alone. Once the step has run, `biomes` holds the real ones.
    @Test(arguments: [
        ("minecraft:empty", nil, false), ("minecraft:structure_starts", "minecraft:plains", false),
        ("minecraft:structure_references", "minecraft:plains", false), ("noise_biomes", nil, false),
        ("minecraft:noise_biomes", "minecraft:plains", false), ("minecraft:biomes", "minecraft:jungle", true),
        ("minecraft:full", "minecraft:jungle", true),
    ] as [(String, String?, Bool)])
    func biomesComeFromTheLatestStepThatRan(status: String, blockBiomes: String?, perBlock: Bool) throws {
        let nbt = chunk(status: status, target: "minecraft:full", sections: [try section(blockBiomes: blockBiomes)])
        let bytes = nbt.serialized()
        for skipping in [[], Chunk.keysNotNeededForTerrain, Chunk.keysNotNeededForBiomes] as [Set<String>] {
            let read = try Chunk(nbt: NBT.read(bytes, skipping: skipping).value), snapshot = read.biomeSnapshot
            #expect(read.section(atBlockY: 0)?.hasPerBlockBiomes == perBlock)
            #expect(snapshot.hasPerBlockBiomes(atBlockY: 0) == perBlock)
            #expect(read.biome(x: 0, y: 0, z: 0) == (perBlock ? blockBiomes : "minecraft:desert"))
            #expect(read.biome(x: 4, y: 0, z: 0) == (perBlock ? blockBiomes : "minecraft:swamp"))
            #expect(snapshot.biome(x: 15, y: 15, z: 15) == (perBlock ? blockBiomes : "minecraft:swamp"))
        }
    }

    /// Without packed data, a one-name palette under `noise_biomes` is one biome in cells, although
    /// the chunk's `status` spelling means per-block storage for `biomes`.
    @Test func oneNameNoisePalettesAreCells() throws {
        var fields = try #require(try section().compound)
        fields["noise_biomes"] = .compound(["palette": .list([.string("minecraft:swamp")])])
        let read = try Chunk(nbt: chunk(status: "minecraft:noise_biomes", target: "minecraft:full", sections: [.compound(fields)]))
        #expect(read.biome(x: 9, y: 9, z: 9) == "minecraft:swamp")
        #expect(read.section(atBlockY: 0)?.hasPerBlockBiomes == false)
    }

    /// Before the biome step, the default biome in `biomes` isn't the chunk's own.
    @Test func theDefaultBiomeIsNotReadAsTheChunksOwn() throws {
        var fields = try #require(try section(blockBiomes: "minecraft:plains").compound)
        fields["noise_biomes"] = nil
        let read = try Chunk(nbt: chunk(status: "minecraft:structure_starts", target: nil, sections: [.compound(fields)]))
        #expect(read.section(atBlockY: 0)?.biomes == nil && read.biomeSnapshot.hasPerBlockBiomes(atBlockY: 0) == nil)
        #expect(read.biome(x: 0, y: 0, z: 0) == nil)
        #expect(read.block(x: 0, y: 0, z: 0)?.id == "minecraft:diamond_ore")
    }

    /// The scans that keep only finished terrain must keep these chunks, and only these.
    @Test func regionReadersKeepFinishedChunks() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let dimension = Dimension(id: "minecraft:overworld", url: root), region = RegionPosition(x: 0, z: 0)
        try Fixtures.write(Fixtures.region([
            .init(localX: 0, localZ: 0, nbt: chunk(status: "minecraft:noise_biomes", target: "minecraft:full",
                                                  sections: [try section(blockBiomes: "minecraft:plains")])),
            .init(localX: 1, localZ: 0, nbt: chunk(x: 1, status: "minecraft:noise_biomes", target: "minecraft:initialize_light",
                                                  sections: [try section()])),
        ]), to: dimension.regionURL(at: region))
        let facts = try dimension.scan(region: region)
        #expect(facts.formats.readable == 2)
        #expect(facts.chunks == [.init(position: .init(x: 0, z: 0), sampledBiome: "minecraft:desert",
                                       biomes: ["minecraft:desert", "minecraft:swamp"])])
        #expect(facts.structures.map(\.id) == ["minecraft:igloo"])
        #expect(facts.paletteBlockIDs == ["minecraft:air", "minecraft:diamond_ore"])
        #expect(facts.inhabitedTimes[0] == 40 && facts.inhabitedTimes[1] == 40)
        #expect(try dimension.countBlocks(region: region, matching: ["minecraft:diamond_ore"]).chunks
            == [.init(x: 0, z: 0): [.init(id: "minecraft:diamond_ore", count: 256, minY: 0, maxY: 15)]])
    }
}
