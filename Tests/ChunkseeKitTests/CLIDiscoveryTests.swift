import Foundation
import ChunkseeKit
import ChunkseeKitTestSupport
import Testing

@Suite struct CLIDiscoveryTests {
    private static let commands = ["", "summary", "scan", "time", "structures", "poi", "creatures", "find", "text"]

    @Test(arguments: CLIDiscoveryTests.commands)
    func unavailableFolderIsAnError(_ command: String) throws {
        let root = try world()
        defer { try? FileManager.default.removeItem(at: root) }
        let folder = directory(in: root).appendingPathComponent(command == "poi" ? "poi" : "region")
        try Data().write(to: folder)

        let result = try run(root, command: command)
        #expect(result.status == 1)
        #expect(result.standardError.contains("could not list region folder: \(folder.path)"))
        #expect(!result.output.contains("minecraft:overworld: 0"))
    }

    @Test(arguments: CLIDiscoveryTests.commands, [false, true])
    func missingAndEmptyFoldersRemainSuccessful(_ command: String, _ empty: Bool) throws {
        let root = try world()
        defer { try? FileManager.default.removeItem(at: root) }
        if empty {
            for folder in ["region", "entities", "poi"] {
                try FileManager.default.createDirectory(at: directory(in: root).appendingPathComponent(folder),
                                                        withIntermediateDirectories: true)
            }
        }

        let result = try run(root, command: command)
        #expect(result.status == 0)
        #expect(result.standardError.isEmpty)
    }

    @Test(arguments: ["find", "text", "creatures"])
    func readableEntitiesSurviveAnUnavailableTerrainFolder(_ command: String) throws {
        let root = try world()
        defer { try? FileManager.default.removeItem(at: root) }
        try Data().write(to: directory(in: root).appendingPathComponent("region"))
        let entities: [NBT] = [
            .compound(["id": .string("minecraft:chest_minecart"),
                       "Pos": .list([.double(1), .double(64), .double(1)]), "Items": .list([book])]),
            Fixtures.mob(["id": .string("minecraft:wolf"), "CustomName": .string("Needle wolf"),
                          "Pos": .list([.double(2), .double(64), .double(2)])]),
        ]
        try Fixtures.write(Fixtures.region([.init(localX: 0, localZ: 0,
            nbt: .compound(["DataVersion": .int(5023), "Entities": .list(entities)]))]),
            to: directory(in: root).appendingPathComponent("entities/r.0.0.mca"))

        let result = try run(root, command: command)
        #expect(result.status == 1)
        #expect(result.standardError.contains("/overworld/region"))
        #expect(result.output.contains(command == "creatures" ? "Needle wolf" : "Needle book"))
        #expect(result.output.contains(command == "creatures" ? "1 minecraft:wolf" : command == "find" ? "1 containers" : "1 matches"))
    }

    @Test(arguments: ["find", "text"])
    func readableTerrainSurvivesAnUnavailableEntitiesFolder(_ command: String) throws {
        let root = try world()
        defer { try? FileManager.default.removeItem(at: root) }
        try Data().write(to: directory(in: root).appendingPathComponent("entities"))
        let chest = NBT.compound(["id": .string("minecraft:chest"), "x": .int(1), "y": .int(64), "z": .int(1),
                                  "Items": .list([book])])
        try Fixtures.write(Fixtures.region([.init(localX: 0, localZ: 0,
            nbt: Fixtures.chunk(x: 0, z: 0, dataVersion: 5023, sections: [], extra: ["block_entities": .list([chest])]))]),
            to: directory(in: root).appendingPathComponent("region/r.0.0.mca"))

        let result = try run(root, command: command)
        #expect(result.status == 1)
        #expect(result.standardError.contains("/overworld/entities"))
        #expect(result.output.contains("Needle book"))
        #expect(result.output.contains(command == "find" ? "1 containers" : "1 matches"))
    }

    @Test(arguments: ["", "summary", "scan", "structures", "poi"])
    func laterReadableDimensionsAreStillReported(_ command: String) throws {
        let root = try world()
        defer { try? FileManager.default.removeItem(at: root) }
        let folder = command == "poi" ? "poi" : "region"
        try Data().write(to: directory(in: root).appendingPathComponent(folder))
        let structure = NBT.compound([
            "id": .string("custom:temple"), "ChunkX": .int(0), "ChunkZ": .int(0),
            "Children": .list([.compound(["id": .string("minecraft:jigsaw"), "BB": .intArray([0, 60, 0, 1, 64, 1])])]),
        ])
        let chunk = Fixtures.chunk(x: 0, z: 0, dataVersion: 5023, sections: [], extra: [
            "structures": .compound(["starts": .compound(["custom:temple": structure])]),
        ])
        try Fixtures.write(Fixtures.region([.init(localX: 0, localZ: 0, nbt: chunk)]),
                           to: directory(in: root, dimension: "the_nether").appendingPathComponent("region/r.0.0.mca"))
        let poi = NBT.compound(["DataVersion": .int(5023), "Sections": .compound([
            "4": .compound(["Valid": .byte(1), "Records": .list([.compound([
                "type": .string("minecraft:home"), "pos": .intArray([1, 64, 1]), "free_tickets": .int(0),
            ])])]),
        ])])
        try Fixtures.write(Fixtures.region([.init(localX: 0, localZ: 0, nbt: poi)]),
                           to: directory(in: root, dimension: "the_nether").appendingPathComponent("poi/r.0.0.mca"))

        let result = try run(root, command: command)
        let unit = command == "scan" ? "chunks" : command == "structures" ? "structures" : command == "poi" ? "points of interest" : "region files"
        #expect(result.status == 1)
        #expect(result.standardError.contains("/overworld/\(folder)"))
        #expect(result.output.contains("minecraft:the_nether: 1 \(unit)"))
        #expect(!result.output.contains("minecraft:overworld: 0"))
    }

    @Test(arguments: ["time", "structures", "poi", "creatures", "find", "text"])
    func anUnreadableRegionIsReportedAfterTheReadableOnes(_ command: String) throws {
        let root = try world()
        defer { try? FileManager.default.removeItem(at: root) }
        let folder = command == "poi" ? "poi" : "region"
        let chunk = savedChunk(for: command)
        try Fixtures.write(Fixtures.region([.init(localX: 0, localZ: 0, nbt: chunk)]),
                           to: directory(in: root).appendingPathComponent("\(folder)/r.0.0.mca"))
        // Only part of the header is there.
        try Data([0]).write(to: directory(in: root).appendingPathComponent("\(folder)/r.-1.0.mca"))

        let result = try run(root, command: command)
        let readable = try #require(["time": "1 chunks with time recorded", "structures": "custom:temple",
                                     "poi": "minecraft:home", "creatures": "1 minecraft:wolf",
                                     "find": "1 containers", "text": "1 matches"][command])
        #expect(result.status == 1)
        #expect(result.output.contains(readable))
        #expect(result.standardError.contains("could not read minecraft:overworld \(folder)/r.-1.0.mca: truncatedHeader"))
    }

    @Test(arguments: ["creatures", "find", "text"], [[], ["region"], ["entities"], ["region", "entities"]])
    func aDamagedFileDoesNotHideTheOtherOneOfItsRegion(_ command: String, _ damaged: [String]) throws {
        let root = try world()
        defer { try? FileManager.default.removeItem(at: root) }
        func wolf(_ name: String) -> NBT {
            Fixtures.mob(["id": .string("minecraft:wolf"), "CustomName": .string("\(name) wolf"),
                          "Pos": .list([.double(2), .double(64), .double(2)])])
        }
        let chest = NBT.compound(["id": .string("minecraft:chest"), "x": .int(1), "y": .int(64), "z": .int(1),
                                  "Items": .list([book])])
        let minecart = NBT.compound(["id": .string("minecraft:chest_minecart"),
                                     "Pos": .list([.double(1), .double(64), .double(1)]), "Items": .list([book])])
        // The mobs are named so that `creatures` lists each one, not only their total.
        let chunks = [
            "region": Fixtures.chunk(x: 0, z: 0, dataVersion: 5023, sections: [], extra: [
                "block_entities": .list([chest]), "entities": .list([wolf("Terrain")]),
            ]),
            "entities": .compound(["DataVersion": .int(5023), "Entities": .list([minecart, wolf("Entity")])]),
        ]
        for (folder, chunk) in chunks {
            let url = directory(in: root).appendingPathComponent("\(folder)/r.0.0.mca")
            try Fixtures.write(Fixtures.region([.init(localX: 0, localZ: 0, nbt: chunk)]), to: url)
            if damaged.contains(folder) { try Data([0]).write(to: url) }
        }

        let result = try run(root, command: command)
        let readable = 2 - damaged.count
        let total = try #require(["creatures": "\(readable) minecraft:wolf", "find": "\(readable) containers",
                                  "text": "\(readable) matches"][command])
        #expect(result.status == (damaged.isEmpty ? 0 : 1))
        #expect(result.output.contains(total) == (command != "creatures" || readable > 0))
        for (folder, found) in [("region", command == "creatures" ? "Terrain wolf" : "minecraft:chest at"),
                                ("entities", command == "creatures" ? "Entity wolf" : "minecraft:chest_minecart at")] {
            #expect(result.output.components(separatedBy: found).count - 1 == (damaged.contains(folder) ? 0 : 1))
            #expect(result.standardError.contains("could not read minecraft:overworld \(folder)/r.0.0.mca: truncatedHeader")
                    == damaged.contains(folder))
        }
    }

    @Test(arguments: ["time", "structures", "poi", "creatures", "find", "text"])
    func aListedFileThatCannotBeOpenedIsNotAnEmptyRegion(_ command: String) throws {
        let root = try world()
        defer { try? FileManager.default.removeItem(at: root) }
        let folder = command == "poi" ? "poi" : "region"
        let files = directory(in: root).appendingPathComponent(folder)
        try FileManager.default.createDirectory(at: files, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: files.appendingPathComponent("r.0.0.mca"),
                                                   withDestinationURL: root.appendingPathComponent("missing"))
        try Data([0]).write(to: files.appendingPathComponent("r.01.0.mca"))

        let result = try run(root, command: command)
        #expect(result.status == 1)
        #expect(result.standardError.contains("could not read minecraft:overworld \(folder)/r.0.0.mca: "))
        #expect(result.standardError.contains("could not read minecraft:overworld \(folder)/r.01.0.mca: Minecraft doesn't use this file name"))
    }

    /// The first region's chunk positions don't fit in an Int; the second's do, but its block positions don't.
    @Test(arguments: ["9223372036854775807", "18014398509481984"])
    func timeReportsARegionWhosePositionsDoNotFit(_ x: String) throws {
        let root = try world()
        defer { try? FileManager.default.removeItem(at: root) }
        let chunk = Fixtures.chunk(x: 0, z: 0, dataVersion: 5023, sections: [], extra: ["InhabitedTime": .long(72_000)])
        for name in ["r.\(x).0.mca", "r.0.0.mca"] {
            try Fixtures.write(Fixtures.region([.init(localX: 0, localZ: 0, nbt: chunk)]),
                               to: directory(in: root).appendingPathComponent("region/\(name)"))
        }

        let result = try run(root, command: "time")
        #expect(result.status == 1)
        #expect(result.output.hasPrefix("1 chunks with time recorded\n  chunk 0, 0 (blocks 0, 0): 1 hours\nerror: "))
        #expect(result.standardError.contains(
            "could not read minecraft:overworld region/r.\(x).0.mca: its chunks' positions are too large"))
        #expect(try run(root, command: "scan").output.contains("ERROR ×1: position mismatch"))
    }

    /// A chunk too large for its region file is saved in a file named after the chunk's position, which doesn't fit here.
    @Test(arguments: ["scan", "time", "structures", "poi", "creatures", "find", "text"])
    func aRegionNumberTooLargeToNameAnExternalChunkOnlyLosesThatChunk(_ command: String) throws {
        let root = try world()
        defer { try? FileManager.default.removeItem(at: root) }
        let folder = directory(in: root).appendingPathComponent(command == "poi" ? "poi" : "region")
        let chunk = savedChunk(for: command), name = "r.\(Int.max).0.mca"
        try Fixtures.write(Fixtures.region([.init(localX: 0, localZ: 0, nbt: chunk, compression: 0x82),
                                            .init(localX: 1, localZ: 0, nbt: chunk)]), to: folder.appendingPathComponent(name))
        try Fixtures.write(Fixtures.region([.init(localX: 0, localZ: 0, nbt: chunk)]), to: folder.appendingPathComponent("r.0.0.mca"))

        let result = try run(root, command: command)
        // `time` and `scan` place chunks by the region's number, so they can't use this file's other chunk either.
        let readable = try #require(["scan": "minecraft:overworld: 1 chunks", "time": "1 chunks with time recorded",
                                     "structures": "2 structures", "poi": "2 points of interest",
                                     "creatures": "2 minecraft:wolf", "find": "2 containers", "text": "2 matches"][command])
        #expect(result.output.contains(readable))
        #expect(result.status == (command == "time" ? 1 : 0))
        #expect(result.output.contains("ERROR ×1: invalidFileName(\"\(name)\")") == (command == "scan"))
        #expect(result.output.contains("ERROR ×1: position mismatch") == (command == "scan"))
    }

    @Test(arguments: ["players", "creatures", "find", "text"], [false, true])
    func anUnreadablePlayerIsReportedAfterTheReadableOnes(_ command: String, _ isNotFound: Bool) throws {
        let root = try world()
        defer { try? FileManager.default.removeItem(at: root) }
        let folder = root.appendingPathComponent("players/data")
        try Fixtures.writeGzippedNBT(.compound(["Inventory": .list([book]), "Dimension": .string("minecraft:overworld"),
            "Pos": .list([.double(1), .double(64), .double(1)]), "ShoulderEntityLeft": Fixtures.mob([
                "id": .string("minecraft:parrot"), "Pos": .list([.double(0), .double(64), .double(0)])])]),
            to: folder.appendingPathComponent("01234567-89ab-cdef-0123-456789abcdef.dat"))
        // A damaged file, or a listed one that isn't found when it's opened. Its name isn't spelled as the game would.
        let unread = folder.appendingPathComponent("11234567-89AB-CDEF-0123-456789ABCDEF.dat")
        if isNotFound {
            try FileManager.default.createSymbolicLink(at: unread, withDestinationURL: folder.appendingPathComponent("gone"))
        } else {
            try Fixtures.write([1, 2, 3], to: unread)
        }

        let result = try run(root, command: command)
        #expect(result.status == 1)
        #expect(result.output.contains(command == "creatures" ? "1 minecraft:parrot" : "01234567"))
        #expect(result.standardError == "error: could not read player 11234567-89ab-cdef-0123-456789abcdef\n")
    }

    @Test(arguments: ["", "players", "creatures", "find", "text"], ["players/data", "playerdata"])
    func aPlayerFolderThatCannotBeListedIsReportedOnce(_ command: String, _ path: String) throws {
        let root = try world()
        defer { try? FileManager.default.removeItem(at: root) }
        let folder = root.appendingPathComponent(path)
        try Fixtures.write([1], to: folder)
        // The folder that older games used can't stand in for the current one: what it has is older.
        if path == "players/data" {
            try Fixtures.writeGzippedNBT(.compound(["Inventory": .list([book]), "Dimension": .string("minecraft:overworld"),
                "Pos": .list([.double(1), .double(64), .double(1)])]),
                to: root.appendingPathComponent("playerdata/01234567-89ab-cdef-0123-456789abcdef.dat"))
        }

        let result = try run(root, command: command)
        #expect(result.status == 1)
        #expect(result.standardError == "error: could not list player folder: \(folder.path)\n")
        #expect(!result.output.contains("01234567"))
        if command.isEmpty { #expect(result.output.contains("Players with data: ?")) }
    }

    @Test(arguments: ["", "players", "creatures", "find", "text"], ["", "players/data", "playerdata"])
    func aWorldWithoutPlayersIsNoError(_ command: String, _ emptyFolder: String) throws {
        let root = try world()
        defer { try? FileManager.default.removeItem(at: root) }
        if !emptyFolder.isEmpty {
            try FileManager.default.createDirectory(at: root.appendingPathComponent(emptyFolder), withIntermediateDirectories: true)
        }

        let result = try run(root, command: command)
        #expect(result.status == 0 && result.standardError.isEmpty)
        if command.isEmpty { #expect(result.output.contains("Players with data: 0")) }
    }

    @Test func anUnreadableMapIsReportedAfterTheReadableOnes() throws {
        let root = try world()
        defer { try? FileManager.default.removeItem(at: root) }
        let maps = root.appendingPathComponent("data/minecraft/maps")
        try Fixtures.writeGzippedNBT(.compound(["data": .compound(["dimension": .string("minecraft:overworld"),
            "xCenter": .int(64), "colors": .byteArray([Int8](repeating: 4, count: MapItem.size * MapItem.size))])]),
            to: maps.appendingPathComponent("1.dat"))
        for id in [10, 9] { try Fixtures.write([1, 2, 3], to: maps.appendingPathComponent("\(id).dat")) }

        let result = try run(root, command: "maps")
        #expect(result.status == 1)
        #expect(result.output.contains("map 1: minecraft:overworld centered 64"))
        #expect(result.standardError == "error: could not read map 9\ncould not read map 10\n")
    }

    /// The older copy is shown, but the current one is in doubt.
    @Test(arguments: [false, true])
    func anOlderMapDoesNotHideAFailureInTheCurrentFolder(_ isFolder: Bool) throws {
        let root = try world()
        defer { try? FileManager.default.removeItem(at: root) }
        try Fixtures.writeGzippedNBT(.compound(["data": .compound(["dimension": .string("minecraft:overworld"),
            "xCenter": .int(64), "colors": .byteArray([Int8](repeating: 4, count: MapItem.size * MapItem.size))])]),
            to: root.appendingPathComponent("data/map_1.dat"))
        let maps = root.appendingPathComponent("data/minecraft/maps")
        try Fixtures.write([1, 2, 3], to: isFolder ? maps : maps.appendingPathComponent("1.dat"))

        let result = try run(root, command: "maps")
        #expect(result.status == 1)
        #expect(result.output.contains("map 1: minecraft:overworld centered 64"))
        #expect(result.standardError == "error: could not " + (isFolder ? "list every map folder of \(root.path)\n" : "read map 1\n"))
    }

    @Test func timeListsChunksWithTheSameTimeByPosition() throws {
        let root = try world()
        defer { try? FileManager.default.removeItem(at: root) }
        let chunk = Fixtures.chunk(x: 0, z: 0, dataVersion: 5023, sections: [], extra: ["InhabitedTime": .long(72_000)])
        for (x, z) in [(1, 0), (-1, 0), (0, 1), (0, 0), (0, -1)] {
            try Fixtures.write(Fixtures.region([.init(localX: 0, localZ: 0, nbt: chunk)]),
                               to: directory(in: root).appendingPathComponent("region/r.\(x).\(z).mca"))
        }
        let result = try run(root, command: "time")
        #expect(result.status == 0)
        #expect(result.output == """
        5 chunks with time recorded
          chunk -32, 0 (blocks -512, 0): 1 hours
          chunk 0, -32 (blocks 0, -512): 1 hours
          chunk 0, 0 (blocks 0, 0): 1 hours
          chunk 0, 32 (blocks 0, 512): 1 hours
          chunk 32, 0 (blocks 512, 0): 1 hours

        """)
    }

    @Test func allUnavailableFoldersAreReportedAfterPlayerResults() throws {
        let root = try world()
        defer { try? FileManager.default.removeItem(at: root) }
        for folder in ["region", "entities"] { try Data().write(to: directory(in: root).appendingPathComponent(folder)) }
        try Fixtures.writeGzippedNBT(.compound(["Inventory": .list([book])]),
                                    to: root.appendingPathComponent("players/data/01234567-89ab-cdef-0123-456789abcdef.dat"))

        let result = try run(root, command: "find")
        #expect(result.status == 1)
        #expect(result.output.contains("player 01234567 inventory: 1 \"Needle book\""))
        #expect(result.standardError.contains("/overworld/region"))
        #expect(result.standardError.contains("/overworld/entities"))
        #expect(result.standardError.split(separator: "\n").count == 2)
    }

    /// One chunk holding something for each command to find: a container with a book, a mob, a structure and time
    /// spent there, or for `poi`, a point of interest.
    private func savedChunk(for command: String) -> NBT {
        let chest = NBT.compound(["id": .string("minecraft:chest"), "x": .int(1), "y": .int(64), "z": .int(1),
                                  "Items": .list([book])])
        let wolf = Fixtures.mob(["id": .string("minecraft:wolf"), "Pos": .list([.double(2), .double(64), .double(2)])])
        let temple = NBT.compound([
            "id": .string("custom:temple"), "ChunkX": .int(0), "ChunkZ": .int(0),
            "Children": .list([.compound(["id": .string("minecraft:jigsaw"), "BB": .intArray([0, 60, 0, 1, 64, 1])])]),
        ])
        let point = NBT.compound(["DataVersion": .int(5023), "Sections": .compound([
            "4": .compound(["Valid": .byte(1), "Records": .list([.compound([
                "type": .string("minecraft:home"), "pos": .intArray([1, 64, 1]), "free_tickets": .int(0),
            ])])]),
        ])])
        return command == "poi" ? point : Fixtures.chunk(x: 0, z: 0, dataVersion: 5023, sections: [], extra: [
            "block_entities": .list([chest]), "entities": .list([wolf]), "InhabitedTime": .long(72_000),
            "structures": .compound(["starts": .compound(["custom:temple": temple])]),
        ])
    }

    private func world() throws -> URL {
        let root = try Fixtures.tempDirectory()
        try Fixtures.writeGzippedNBT(.compound(["Data": .compound(["LevelName": .string("Discovery"), "DataVersion": .int(5023)])]),
                                    to: root.appendingPathComponent("level.dat"))
        try FileManager.default.createDirectory(at: directory(in: root), withIntermediateDirectories: true)
        return root
    }

    private func directory(in root: URL, dimension: String = "overworld") -> URL {
        root.appendingPathComponent("dimensions/minecraft/\(dimension)")
    }

    private func run(_ root: URL, command: String) throws -> (status: Int32, output: String, standardError: String) {
        try Fixtures.runCLI(root, command: command.isEmpty ? nil : command,
                            arguments: command == "find" || command == "text" ? ["needle"] : [])
    }

    private var book: NBT {
        .compound(["id": .string("minecraft:written_book"), "count": .int(1), "components": .compound([
            "minecraft:custom_name": .string("Needle book"),
            "minecraft:written_book_content": .compound([
                "title": .compound(["raw": .string("Needle book")]), "author": .string("Tester"),
                "pages": .list([.compound(["raw": .string("Needle in a page")])]),
            ]),
        ])])
    }
}
