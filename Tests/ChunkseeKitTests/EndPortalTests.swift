@testable import ChunkseeKit
import ChunkseeKitTestSupport
import Foundation
import Testing

@Suite struct EndPortalTests {
    /// The ring's 12 frames around a 3 by 3 middle, as local X/Z in a 5 by 5 square.
    private static let ring = (0..<25).map { (x: $0 % 5, z: $0 / 5) }.filter { cell in
        [0, 4].contains(cell.x) != [0, 4].contains(cell.z)
    }

    private func frame(eye: Bool) -> NBT {
        .compound(["Name": .string("minecraft:end_portal_frame"),
                   "Properties": .compound(["facing": .string("north"), "eye": .string(eye ? "true" : "false")])])
    }

    private func scan(_ chunks: [Fixtures.RegionChunk], region: RegionPosition) throws -> RegionFacts {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let dimension = Dimension(id: "example:world", url: root)
        try Fixtures.write(Fixtures.region(chunks), to: dimension.regionURL(at: region))
        let facts = try dimension.scan(region: region)
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        let restored = try PropertyListDecoder().decode(RegionFacts.self, from: encoder.encode(facts))
        #expect(restored.endPortalFrames == facts.endPortalFrames && restored.endPortalBlocks == facts.endPortalBlocks)
        #expect(restored.endGateways == facts.endGateways)
        return facts
    }

    /// Chunk (-32, 1) of region (-1, 0), section Y -3: the portal's corner is block (-512 + 2, -43, 16 + 6).
    private func portal(eyes: Int, isLit: Bool) throws -> RegionFacts {
        var blocks = [Int](repeating: 0, count: 4096)
        for (index, cell) in Self.ring.enumerated() {
            blocks[5 << 8 | (cell.z + 6) << 4 | (cell.x + 2)] = index < eyes ? 2 : index == eyes ? 4 : 1
        }
        if isLit { for i in 0..<9 { blocks[5 << 8 | (i / 3 + 7) << 4 | (i % 3 + 3)] = 3 } }
        let air: NBT = .compound(["Name": .string("minecraft:air")])
        let section = Fixtures.section(y: -3, palette: [air, frame(eye: false), frame(eye: true),
                                                        .compound(["Name": .string("minecraft:end_portal")]),
                                                        // The game saves a north-facing frame without an eye by name alone.
                                                        .compound(["Name": .string("minecraft:end_portal_frame")])], indices: blocks)
        let plain = Fixtures.section(y: 0, palette: [air])
        return try scan([
            .init(localX: 0, localZ: 1, nbt: Fixtures.chunk(x: -32, z: 1, sections: [section, plain], extra: ["status": .string("minecraft:full")])),
            .init(localX: 1, localZ: 1, nbt: Fixtures.chunk(x: -31, z: 1, sections: [plain], extra: ["status": .string("minecraft:full")])),
        ], region: .init(x: -1, z: 0))
    }

    @Test func eachFrameHasItsPlaceAndWhetherItHoldsAnEye() throws {
        #expect(Self.ring.count == 12)
        let facts = try portal(eyes: 7, isLit: false)
        #expect(facts.endPortalFrames.count == 12 && facts.endPortalFrames.filter(\.hasEye).count == 7)
        #expect(Set(facts.endPortalFrames.map(\.position)) == Set(Self.ring.map {
            BlockPosition(blockX: -510 + $0.x, blockY: -43, blockZ: 22 + $0.z)
        }))
        #expect(facts.endPortalFrames.first == EndPortalFrame(position: .init(blockX: -509, blockY: -43, blockZ: 22), hasEye: true))
        // The palette still names the block, but none is placed.
        #expect(facts.paletteBlockIDs.contains("minecraft:end_portal") && facts.endPortalBlocks.isEmpty)
    }

    @Test func aLitPortalAlsoHasPortalBlocks() throws {
        let facts = try portal(eyes: 12, isLit: true)
        #expect(facts.endPortalFrames.count == 12 && facts.endPortalFrames.allSatisfy(\.hasEye))
        #expect(Set(facts.endPortalBlocks) == Set((0..<9).map {
            BlockPosition(blockX: -509 + $0 % 3, blockY: -43, blockZ: 23 + $0 / 3)
        }))
    }

    /// Minecraft reads a missing or empty namespace as its own. Another namespace is another block.
    @Test func aSavedNameWithoutANamespaceIsTheGamesOwn() throws {
        let names = ["minecraft:air", "end_portal_frame", ":end_portal_frame", "example:end_portal_frame",
                     "end_portal", ":end_portal", "example:end_portal"]
        let palette = names.enumerated().map { index, name in
            NBT.compound(["Name": .string(name), "Properties": .compound(index == 1 ? ["eye": .string("true")] : [:])])
        }
        let blocks = (0..<4096).map { $0 < names.count ? $0 : 0 } // Each name once, along X.
        let facts = try scan([.init(localX: 0, localZ: 0, nbt: Fixtures.chunk(x: 0, z: 0, sections: [
            Fixtures.section(y: 0, palette: palette, indices: blocks),
        ]))], region: .init(x: 0, z: 0))
        func place(_ x: Int) -> BlockPosition { .init(blockX: x, blockY: 0, blockZ: 0) }
        #expect(facts.endPortalFrames == [.init(position: place(1), hasEye: true), .init(position: place(2), hasEye: false)])
        #expect(facts.endPortalBlocks == [place(4), place(5)])
        #expect(facts.paletteBlockIDs == Set(names))
        // The looked-up texts follow the same rule as any other ID.
        #expect(EndPortalFrame.blockIDs.allSatisfy { Identifier($0)?.description == "minecraft:end_portal_frame" })
        #expect(Chunk.endPortalBlockIDs.allSatisfy { Identifier($0)?.description == "minecraft:end_portal" })
    }

    @Test func gatewaysKeepTheirSavedExit() throws {
        func gateway(_ x: Int32, _ fields: [String: NBT] = [:]) -> NBT {
            .compound(["id": .string("minecraft:end_gateway"), "x": .int(x), "y": .int(75), "z": .int(-3)].merging(fields) { $1 })
        }
        let facts = try scan([.init(localX: 6, localZ: 31, nbt: Fixtures.chunk(x: 6, z: -1, sections: [], extra: [
            "block_entities": .list([
                gateway(96, ["exit_portal": .intArray([1024, 60, -8]), "Age": .long(500), "ExactTeleport": .byte(1)]),
                gateway(97, ["ExitPortal": .compound(["X": .int(-1200), "Y": .int(61), "Z": .int(9)])]),
                gateway(98),
                gateway(99, ["exit_portal": .intArray([1, 2])]),
                .compound(["id": .string("minecraft:end_gateway"), "exit_portal": .intArray([1, 2, 3])]),
                .compound(["id": .string("minecraft:end_portal"), "x": .int(100), "y": .int(75), "z": .int(-3)]),
            ]),
        ]))], region: .init(x: 0, z: -1))
        let exits: [BlockPosition?] = [.init(blockX: 1024, blockY: 60, blockZ: -8), .init(blockX: -1200, blockY: 61, blockZ: 9), nil, nil]
        #expect(facts.endGateways == exits.enumerated().map { index, exit in
            EndGateway(position: .init(blockX: 96 + index, blockY: 75, blockZ: -3), exit: exit)
        })
    }
}
