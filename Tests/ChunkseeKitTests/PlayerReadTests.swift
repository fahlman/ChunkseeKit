import ChunkseeKit
import ChunkseeKitTestSupport
import Foundation
import Testing

@Suite struct PlayerReadTests {
    private static let ids = ["01234567-89ab-cdef-0123-456789abcdef", "11234567-89ab-cdef-0123-456789abcdef"]
        .map { UUID(uuidString: $0)! }

    /// A world whose `level.dat` holds the second player when `embedding` is true, as older singleplayer worlds do.
    private func withWorld(embedding: Bool = false, _ body: (World, URL) throws -> Void) throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        var level: [String: NBT] = ["LevelName": .string("Player reads"), "DataVersion": .int(5023)]
        if embedding {
            level["singleplayer_uuid"] = .intArray([0x1123_4567, Int32(bitPattern: 0x89ab_cdef), 0x0123_4567, Int32(bitPattern: 0x89ab_cdef)])
            level["Player"] = player(x: 100)
        }
        try Fixtures.writeGzippedNBT(.compound(["Data": .compound(level)]), to: root.appendingPathComponent("level.dat"))
        try body(World(contentsOf: root), root.appendingPathComponent("players/data"))
    }

    private func player(x: Double) -> NBT {
        .compound(["Dimension": .string("minecraft:overworld"), "Pos": .list([.double(x), .double(64), .double(0)])])
    }

    private func file(_ index: Int, in folder: URL) -> URL {
        folder.appendingPathComponent(Self.ids[index].uuidString.lowercased() + ".dat")
    }

    @Test func missingAndEmptyFoldersEstablishAWorldWithoutPlayers() throws {
        try withWorld { world, folder in
            for createFolder in [false, true] {
                if createFolder { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
                let read = world.readPlayers()
                #expect(read.players.isEmpty && read.unresolvedIDs.isEmpty && read.isListingComplete)
                #expect(world.readPlayerUUIDs().isComplete && world.playerUUIDs().isEmpty)
            }
        }
    }

    @Test func anUnreadablePlayerStaysUnresolvedBesideReadableOnes() throws {
        try withWorld { world, folder in
            try Fixtures.writeGzippedNBT(player(x: 10), to: file(0, in: folder))
            try Fixtures.write([1, 2, 3], to: file(1, in: folder))
            let failed = world.readPlayers()
            #expect(failed.players.map(\.uuid) == [Self.ids[0]] && failed.players.first?.position?.x == 10)
            #expect(failed.unresolvedIDs == [Self.ids[1]] && failed.isListingComplete)
            #expect(world.players().map(\.uuid) == failed.players.map(\.uuid))

            try Fixtures.writeGzippedNBT(player(x: 20), to: file(1, in: folder))
            let repaired = world.readPlayers()
            #expect(Set(repaired.players.map(\.uuid)) == Set(Self.ids) && repaired.unresolvedIDs.isEmpty)
            try FileManager.default.removeItem(at: file(1, in: folder))
            let removed = world.readPlayers()
            #expect(removed.players.map(\.uuid) == [Self.ids[0]])
            #expect(removed.unresolvedIDs.isEmpty && removed.isListingComplete)
        }
    }

    @Test func aFolderThatCannotBeListedLeavesEveryPlayerInDoubt() throws {
        for embedding in [false, true] {
            try withWorld(embedding: embedding) { world, folder in
                // A file in the folder's place fails to list whatever the test user's permissions are.
                try Fixtures.write([1], to: folder)
                let read = world.readPlayers()
                #expect(!read.isListingComplete && !world.readPlayerUUIDs().isComplete)
                #expect(read.players.map(\.uuid) == (embedding ? [Self.ids[1]] : []))
                #expect(read.unresolvedIDs == (embedding ? [Self.ids[1]] : []))
            }
        }
    }

    @Test func theCopyInTheLevelFileDoesNotSettleAnUnreadablePlayerFile() throws {
        try withWorld(embedding: true) { world, folder in
            let settled = world.readPlayers()
            #expect(settled.players.map(\.position?.x) == [100] && settled.unresolvedIDs.isEmpty)
            try Fixtures.write([1, 2, 3], to: file(1, in: folder))
            let failed = world.readPlayers()
            #expect(failed.players.map(\.position?.x) == [100] && failed.unresolvedIDs == [Self.ids[1]])
        }
    }
}
