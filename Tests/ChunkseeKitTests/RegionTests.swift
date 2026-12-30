import Foundation
import ChunkseeKitTestSupport
import Testing
@testable import ChunkseeKit

@Suite struct RegionTests {
    @Test func readsChunksWithEachCompression() throws {
        let dir = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let stone = [Fixtures.section(y: 0, palette: [.string("minecraft:stone")])]
        let chunks = [UInt8(1), 2, 3, 4].enumerated().map { i, c in
            Fixtures.RegionChunk(localX: i, localZ: 31, nbt: Fixtures.chunk(x: -32 + i, z: -1, sections: stone), compression: c)
        }
        let url = dir.appendingPathComponent("r.-1.-1.mca")
        try Fixtures.write(try Fixtures.region(chunks), to: url)

        let region = try RegionFile(contentsOf: url)
        #expect((region.x, region.z) == (-1, -1))
        #expect(region.chunkCoordinates.count == 4)
        #expect(try region.chunkNBT(localX: 10, localZ: 10) == nil)
        #expect(try RegionFile(contentsOf: url, reading: .neededChunks).chunkNBT(localX: 10, localZ: 10) == nil)
        #expect(try region.timestamp(localX: 0, localZ: 31) == Date(timeIntervalSince1970: 1_700_000_000))
        for i in 0..<4 {
            let chunk = try Chunk(nbt: #require(try region.chunkNBT(localX: i, localZ: 31)))
            #expect(chunk.x == -32 + i)
            #expect(chunk.block(x: 0, y: 3, z: 0)?.id == "minecraft:stone")
            let direct = try RegionFile(contentsOf: url, reading: .neededChunks).chunkNBT(localX: i, localZ: 31)
            #expect(direct == Fixtures.chunk(x: -32 + i, z: -1, sections: stone))
            #expect(try RegionFile(contentsOf: url, reading: .neededChunks).chunkNBT(localX: i, localZ: 31, skipping: ["sections"])
                == region.chunkNBT(localX: i, localZ: 31, skipping: ["sections"]))
        }
    }

    @Test func readsExternalChunk() throws {
        let dir = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let nbt = Fixtures.chunk(x: 33, z: 2, sections: [])
        try Fixtures.write(try Fixtures.region([.init(localX: 1, localZ: 2, nbt: nbt, compression: 0x82)]),
                           to: dir.appendingPathComponent("r.1.0.mca"))
        try Fixtures.write(try Compression.deflate(nbt.serialized()), to: dir.appendingPathComponent("c.33.2.mcc"))
        let region = try RegionFile(contentsOf: dir.appendingPathComponent("r.1.0.mca"))
        #expect(try region.chunkNBT(localX: 1, localZ: 2) == nbt)
        #expect(try RegionFile(contentsOf: region.url, reading: .neededChunks).chunkNBT(localX: 1, localZ: 2) == nbt)
    }

    @Test func reportsMissingExternalChunk() throws {
        let dir = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        try Fixtures.write(try Fixtures.region([.init(localX: 0, localZ: 0, nbt: .compound([:]), compression: 0x82)]),
                           to: dir.appendingPathComponent("r.0.0.mca"))
        let region = try RegionFile(contentsOf: dir.appendingPathComponent("r.0.0.mca"))
        #expect(throws: RegionError.missingExternalChunk("c.0.0.mcc")) { try region.chunkNBT(localX: 0, localZ: 0) }
        #expect(throws: RegionError.missingExternalChunk("c.0.0.mcc")) {
            try RegionFile(contentsOf: region.url, reading: .neededChunks).chunkNBT(localX: 0, localZ: 0)
        }
    }

    @Test func savedFileNamesGiveTheirRegion() throws {
        for (name, x, z) in [("r.0.0.mca", 0, 0), ("r.-3.12.mca", -3, 12), ("c.0.31.mcc", 0, 0), ("c.32.-1.mcc", 1, -1),
                             ("c.-32.-33.mcc", -1, -2), ("c.\(Int.min).\(Int.max).mcc", Int.min >> 5, Int.max >> 5)] {
            #expect(RegionFile.region(ofFileNamed: name) == RegionPosition(x: x, z: z), "\(name)")
        }
        for name in ["", "level.dat", "r.0.0.mcc", "c.0.0.mca", "c.0.mcc", "c.0.0.0.mcc", "c.+1.0.mcc", "c.01.0.mcc", "c..0.0.mcc",
                     "c.9223372036854775808.0.mcc", "tmp1.mcc", "r.x.0.mca", "r..1.0.mca", "r.1.0.mca.", "r.01.0.mca", "r.+1.0.mca",
                     "r.-0.0.mca", "r.9223372036854775808.0.mca"] {
            #expect(RegionFile.region(ofFileNamed: name) == nil, "\(name)")
        }
        // Other spellings still parse, so that a listing can show such a file.
        for name in ["r..1.0.mca", "r.1.0.mca.", "r.01.0.mca"] {
            let position = RegionFile.parseCoordinates(name)
            #expect(position?.x == 1 && position?.z == 0, "\(name)")
        }
        // The name a region file looks for is the one that leads back to it.
        let dir = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("r.-2.3.mca")
        try Fixtures.write(try Fixtures.region([.init(localX: 31, localZ: 0, nbt: .compound([:]), compression: 0x82)]), to: url)
        var missing: String?
        do { _ = try RegionFile(contentsOf: url).chunkNBT(localX: 31, localZ: 0) } catch RegionError.missingExternalChunk(let name) { missing = name }
        #expect(missing == "c.-33.96.mcc")
        #expect(missing.flatMap(RegionFile.region(ofFileNamed:)) == RegionPosition(x: -2, z: 3))
    }

    @Test func emptyRegionFile() throws {
        let dir = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        try Fixtures.write([], to: dir.appendingPathComponent("r.0.0.mca"))
        #expect(try RegionFile(contentsOf: dir.appendingPathComponent("r.0.0.mca")).chunkCoordinates.isEmpty)
        #expect(try RegionFile(contentsOf: dir.appendingPathComponent("r.0.0.mca"), reading: .neededChunks).chunkNBT(localX: 0, localZ: 0) == nil)
    }

    @Test func tasksShareOneOpenRegion() async throws {
        let dir = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("r.0.0.mca")
        try Fixtures.write(try Fixtures.region((0..<64).map { index in
            .init(localX: index % 32, localZ: index / 32, nbt: .compound(["index": .int(Int32(index))]),
                  timestamp: 1_700_000_000 + UInt32(index))
        }), to: url)
        let copied = try RegionFile(contentsOf: url)
        let opened = try RegionFile(contentsOf: url, reading: .neededChunks)
        #expect(opened.chunkCoordinates.map { [$0.localX, $0.localZ] } == copied.chunkCoordinates.map { [$0.localX, $0.localZ] })
        #expect(try opened.timestamp(localX: 5, localZ: 1) == Date(timeIntervalSince1970: 1_700_000_037))
        let found = try await withThrowingTaskGroup(of: (Int, Int?).self) { group in
            for (x, z) in opened.chunkCoordinates {
                group.addTask { (x + z * 32, try opened.chunkNBT(localX: x, localZ: z)?["index"]?.int) }
            }
            return try await group.reduce(into: [Int: Int]()) { $0[$1.0] = $1.1 }
        }
        #expect(found == Dictionary(uniqueKeysWithValues: (0..<64).map { ($0, $0) }))
    }

    /// A save can give one chunk's sectors to another. Nothing read through the old header counts then.
    @Test func anOpenRegionNeverReadsThroughAnOldHeader() throws {
        let dir = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("r.0.0.mca")
        func chunk(_ x: Int) -> Fixtures.RegionChunk { .init(localX: x, localZ: 0, nbt: .compound(["x": .int(Int32(x))])) }
        let changes: [(FileHandle) throws -> Void] = [
            { try $0.write(contentsOf: Data(Fixtures.region([chunk(1), chunk(0)]))) }, // The two trade sectors.
            { try $0.truncate(atOffset: 8192) },
            { try $0.truncate(atOffset: 0) },
        ]
        for change in changes {
            try Fixtures.write(try Fixtures.region([chunk(0), chunk(1)]), to: url)
            let copied = try RegionFile(contentsOf: url), opened = try RegionFile(contentsOf: url, reading: .neededChunks)
            #expect(try opened.chunkNBT(localX: 0, localZ: 0)?["x"]?.int == 0)
            let game = try FileHandle(forWritingTo: url)
            try change(game)
            try game.close()
            for x in 0...2 { // The third was never saved, but the new file could hold it.
                #expect(throws: RegionError.changedSinceOpened) { try opened.chunkNBT(localX: x, localZ: 0) }
                #expect(try copied.chunkNBT(localX: x, localZ: 0)?["x"]?.int == (x < 2 ? x : nil))
            }
        }
        try Fixtures.write(try Fixtures.region([chunk(1), chunk(0)]), to: url)
        let dimension = Dimension(id: "minecraft:overworld", url: dir)
        try Fixtures.write([UInt8](Data(contentsOf: url)), to: dimension.regionURL(x: 0, z: 0))
        #expect(try dimension.region(x: 0, z: 0, reading: .neededChunks)?.chunkNBT(localX: 0, localZ: 0)?["x"]?.int == 0)
    }

    /// Skipping these chunks as damaged would make an incomplete visit look complete.
    @Test func aVisitStopsWhenTheOpenFileChanges() throws {
        let dir = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("r.0.0.mca")
        func region(_ xs: Range<Int>) throws -> [UInt8] {
            try Fixtures.region(xs.map { .init(localX: $0, localZ: 0, nbt: .compound(["x": .int(Int32($0))])) })
        }
        func change(to xs: Range<Int>) throws {
            let game = try FileHandle(forWritingTo: url)
            defer { try? game.close() }
            try game.truncate(atOffset: 0)
            try game.write(contentsOf: Data(region(xs)))
        }
        for saved in [0..<3, 0..<0] { // Also a region that had no chunks yet.
            try Fixtures.write(try region(saved), to: url)
            let copied = try RegionFile(contentsOf: url), opened = try RegionFile(contentsOf: url, reading: .neededChunks)
            try change(to: 1..<4)
            var visits = [Int]()
            #expect(throws: RegionError.changedSinceOpened) { try opened.forEachChunk { x, _, _ in visits.append(x) } }
            #expect(visits.isEmpty)
            // Whatever is built on a visit fails with it. An empty answer would look like an empty region.
            #expect(throws: RegionError.changedSinceOpened) { try opened.inhabitedTimes() }
            #expect(throws: RegionError.changedSinceOpened) { try opened.pointsOfInterest() }
            for folder in [ChunkseeKit.Dimension.Folder.terrain, .entities] {
                #expect(throws: RegionError.changedSinceOpened) { try opened.creatures(from: folder) }
                #expect(throws: RegionError.changedSinceOpened) { try opened.containers(from: folder) }
                #expect(throws: RegionError.changedSinceOpened) { try opened.contents(from: folder) }
            }
            try copied.forEachChunk { x, _, _ in visits.append(x) }
            #expect(visits == Array(saved))
        }

        try Fixtures.write(try region(0..<3), to: url)
        let opened = try RegionFile(contentsOf: url, reading: .neededChunks)
        var visits = [Int]()
        #expect(throws: RegionError.changedSinceOpened) {
            try opened.forEachChunk { x, _, _ in
                visits.append(x)
                try change(to: 0..<3) // The game saves the same chunks again after the first one was read.
            }
        }
        #expect(visits == [0])
    }

    @Test func aVisitSkipsDamagedChunksAndPassesOnItsCallersErrors() throws {
        struct Stopped: Error {}
        let dir = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("r.0.0.mca")
        var bytes = try Fixtures.region((0..<3).map { .init(localX: $0, localZ: 0, nbt: .compound([:])) })
        bytes[Int(bytes[4 + 2]) * 4096 + 4] = 99 // The second chunk names a compression that doesn't exist.
        try Fixtures.write(bytes, to: url)
        for reading in [RegionFile.Reading.wholeFile, .neededChunks] {
            let region = try RegionFile(contentsOf: url, reading: reading)
            #expect(throws: RegionError.unknownCompression(99)) { try region.chunkNBT(localX: 1, localZ: 0) }
            var visits = [Int]()
            try region.forEachChunk { x, _, _ in visits.append(x) }
            #expect(visits == [0, 2])
            #expect(throws: Stopped.self) { try region.forEachChunk { _, _, _ in throw Stopped() } }
        }
    }

    @Test func anOpenRegionDoesNotTakeAReplacementsExternalChunk() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let folder = root.appendingPathComponent("region")
        let url = folder.appendingPathComponent("r.0.0.mca")
        func save(_ text: String) throws {
            let nbt = NBT.compound(["text": .string(text)])
            try Fixtures.write(try Fixtures.region([.init(localX: 0, localZ: 0, nbt: nbt, compression: 0x82)]), to: url)
            try Fixtures.write(try Compression.deflate(nbt.serialized()), to: folder.appendingPathComponent("c.0.0.mcc"))
        }
        try save("before")
        let opened = try RegionFile(contentsOf: url, reading: .neededChunks)
        #expect(try opened.chunkNBT(localX: 0, localZ: 0)?["text"]?.string == "before")
        // The open file itself doesn't change when its folder is moved and another takes its place.
        try FileManager.default.moveItem(at: folder, to: root.appendingPathComponent("moved"))
        #expect(throws: RegionError.changedSinceOpened) { try opened.chunkNBT(localX: 0, localZ: 0) }
        try save("after")
        #expect(throws: RegionError.changedSinceOpened) { try opened.chunkNBT(localX: 0, localZ: 0) }
        #expect(try RegionFile(contentsOf: url, reading: .neededChunks).chunkNBT(localX: 0, localZ: 0)?["text"]?.string == "after")
    }

    @Test func externalChunksOfFarRegions() throws {
        let dir = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let nbt = NBT.compound(["text": .string("far")])
        let file = try Fixtures.region([.init(localX: 1, localZ: 2, nbt: nbt, compression: 0x82)])
        try Fixtures.write(try Compression.deflate(nbt.serialized()), to: dir.appendingPathComponent("c.-63.-30.mcc"))
        for reading in [RegionFile.Reading.wholeFile, .neededChunks] {
            for name in ["r.\(Int.max).0.mca", "r.0.\(Int.min).mca"] {
                let url = dir.appendingPathComponent(name)
                try Fixtures.write(file, to: url)
                #expect(throws: RegionError.invalidFileName(name)) {
                    try RegionFile(contentsOf: url, reading: reading).chunkNBT(localX: 1, localZ: 2)
                }
            }
            let url = dir.appendingPathComponent("r.-2.-1.mca")
            try Fixtures.write(file, to: url)
            #expect(try RegionFile(contentsOf: url, reading: reading).chunkNBT(localX: 1, localZ: 2) == nbt)
        }
    }

    /// Code that passes these functions around, not only code that calls them, keeps compiling.
    @Test func openingWithoutAChoiceIsStillItsOwnFunction() throws {
        let dir = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let dimension = Dimension(id: "minecraft:overworld", url: dir)
        try Fixtures.write([], to: dimension.regionURL(x: 0, z: 0))
        let open: (URL) throws -> RegionFile = RegionFile.init(contentsOf:)
        let find = dimension.region(_:x:z:)
        #expect(try open(dimension.regionURL(x: 0, z: 0)).url == find(.terrain, 0, 0)?.url)
        #expect(try dimension.region(x: 0, z: 0)?.x == 0 && dimension.region(.pointsOfInterest, x: 0, z: 0) == nil)
    }

    @Test func bothReadPathsRejectInvalidChunkLocationsLengthsAndCompression() throws {
        let dir = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("r.0.0.mca")
        let valid = try Fixtures.region([.init(localX: 0, localZ: 0,
            nbt: .compound(["text": .string(String(repeating: "x", count: 5000))]), compression: 3)])
        var samples: [([UInt8], RegionError)] = [([1], .truncatedHeader)]
        var missingSector = valid; missingSector[0] = 127
        samples.append((missingSector, .invalidChunkLength))
        for prefix in [[UInt8](repeating: 0, count: 4), [255, 255, 255, 255], [127, 255, 255, 255]] {
            var invalid = valid; invalid.replaceSubrange(8192..<8196, with: prefix)
            samples.append((invalid, .invalidChunkLength))
        }
        var shortSector = valid; shortSector[3] = 1
        samples.append((shortSector, .invalidChunkLength))
        samples.append((Array(valid.prefix(8200)), .invalidChunkLength))
        var compression = valid; compression[8196] = 99
        samples.append((compression, .unknownCompression(99)))
        for (bytes, error) in samples {
            try Fixtures.write(bytes, to: url)
            #expect(throws: error) { try RegionFile(contentsOf: url).chunkNBT(localX: 0, localZ: 0) }
            #expect(throws: error) { try RegionFile(contentsOf: url, reading: .neededChunks).chunkNBT(localX: 0, localZ: 0) }
        }
        try Fixtures.write(valid, to: url)
        #expect(throws: RegionError.chunkOutOfBounds(localX: -1, localZ: 0)) {
            try RegionFile(contentsOf: url, reading: .neededChunks).chunkNBT(localX: -1, localZ: 0)
        }
    }
}
