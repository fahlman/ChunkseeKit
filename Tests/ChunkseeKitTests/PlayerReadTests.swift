@testable import ChunkseeKit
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

    /// Something in a folder's way, so that the folder can't be listed but isn't missing either.
    enum Obstacle: CaseIterable {
        case file, linkToNothing, lockedFolder

        func put(at url: URL) throws {
            let manager = FileManager.default, parent = url.deletingLastPathComponent()
            switch self {
            case .file: try Fixtures.write([1], to: url)
            case .linkToNothing:
                try manager.createDirectory(at: parent, withIntermediateDirectories: true)
                try manager.createSymbolicLink(at: url, withDestinationURL: parent.appendingPathComponent("gone"))
            case .lockedFolder:
                try manager.createDirectory(at: url, withIntermediateDirectories: true)
                try manager.setAttributes([.posixPermissions: 0], ofItemAtPath: url.path)
            }
        }

        func remove(from url: URL) throws {
            if self == .lockedFolder { try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path) }
            try FileManager.default.removeItem(at: url)
        }
    }

    @Test(arguments: ["players/data", "players", "playerdata"], Obstacle.allCases)
    func aBlockedFolderIsNotAWorldWithoutPlayers(_ path: String, _ obstacle: Obstacle) throws {
        try withWorld { world, current in
            let older = world.url.appendingPathComponent("playerdata"), isCurrent = path != "playerdata"
            // What an upgraded world still has in the older folder can only be an older save of the blocked files.
            if isCurrent { try Fixtures.writeGzippedNBT(player(x: 30), to: file(0, in: older)) }
            let blocked = world.url.appendingPathComponent(path)
            try obstacle.put(at: blocked)
            defer { try? obstacle.remove(from: blocked) }

            let listing = world.readPlayerUUIDs(), read = world.readPlayers()
            #expect(!listing.isComplete && listing.uuids.isEmpty)
            #expect(!read.isListingComplete && read.players.isEmpty && read.unresolvedIDs.isEmpty)
            let directory = isCurrent ? current : older
            #expect(listing.directory.path == directory.path && read.directory.path == directory.path)
            #expect(throws: (any Error).self) { try world.playerData(Self.ids[0]) }

            try obstacle.remove(from: blocked)
            let cleared = world.readPlayers()
            #expect(cleared.isListingComplete && cleared.players.map(\.position?.x) == (isCurrent ? [30] : []))
        }
    }

    /// Whether anyone else has a file can't be known, so nobody else is reported as having none.
    @Test func aFolderThatCanBeSearchedButNotListedStillGivesAPlayerByName() throws {
        try withWorld { world, folder in
            try Fixtures.writeGzippedNBT(player(x: 10), to: file(0, in: folder))
            #expect(try world.playerData(Self.ids[1]) == nil)
            try FileManager.default.setAttributes([.posixPermissions: 0o300], ofItemAtPath: folder.path)
            defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path) }
            #expect(!world.readPlayers().isListingComplete)
            #expect(try world.playerData(Self.ids[0])?["Pos"]?[0]?.double == 10)
            #expect(throws: (any Error).self) { try world.playerData(Self.ids[1]) }
        }
    }

    /// The file is listed but can't be found when it's opened, as with a link whose target is gone.
    @Test(arguments: [false, true])
    func aListedPlayerWhoseFileIsNotFoundStaysUnresolved(_ embedding: Bool) throws {
        try withWorld(embedding: embedding) { world, folder in
            try Fixtures.writeGzippedNBT(player(x: 10), to: file(0, in: folder))
            try FileManager.default.createSymbolicLink(at: file(1, in: folder), withDestinationURL: folder.appendingPathComponent("gone"))
            #expect(world.playerUUIDs() == Self.ids)
            let failed = world.readPlayers()
            #expect(Set(failed.players.map(\.position?.x)) == (embedding ? [10, 100] : [10]))
            #expect(failed.unresolvedIDs == [Self.ids[1]] && failed.isListingComplete)
            if embedding { #expect(try world.playerData(Self.ids[1])?["Pos"]?[0]?.double == 100) }
            else { #expect(throws: (any Error).self) { try world.playerData(Self.ids[1]) } }

            try Fixtures.writeGzippedNBT(player(x: 20), to: folder.appendingPathComponent(file(1, in: folder).lastPathComponent + "_old"))
            let recovered = world.readPlayers()
            #expect(Set(recovered.players.map(\.position?.x)) == [10, 20] && recovered.unresolvedIDs.isEmpty)
        }
    }

    @Test(arguments: [".dat", ".dat_old"])
    func aPlayerIsReadByTheNameThatWasListed(_ suffix: String) throws {
        try withWorld { world, folder in
            let id = Self.ids[0]   // `uuidString` is uppercase; the game writes lowercase
            try Fixtures.writeGzippedNBT(player(x: 10), to: folder.appendingPathComponent(id.uuidString + suffix))
            try Fixtures.writeGzippedNBT(player(x: 20), to: file(1, in: folder))
            let listing = world.readPlayerUUIDs()
            #expect(listing.uuids == Self.ids && listing.files[id]?.map(\.lastPathComponent) == [id.uuidString + ".dat"])
            let read = world.readPlayers()
            #expect(Set(read.players.map(\.position?.x)) == [10, 20] && read.unresolvedIDs.isEmpty)
            #expect(try world.playerData(id)?["Pos"]?[0]?.double == 10)
        }
    }

    /// Most Macs' volumes take both spellings for one file, so the names and the reading are tested apart.
    @Test func otherSpellingsAreKeptAndReadOnlyWhenTheGamesOwnFileIsGone() throws {
        let id = Self.ids[0], own = id.uuidString.lowercased(), other = id.uuidString
        #expect(World.playerFiles(named: ["\(other).dat", "\(own).dat_old", "\(own).dat", "notes.dat", "\(own).txt"])
                == [id: ["\(own).dat", "\(other).dat"]])
        #expect(World.playerFiles(named: ["\(other).dat_old"]) == [id: ["\(other).dat"]])

        try withWorld { _, folder in
            let files = [file(0, in: folder), file(1, in: folder)]
            func x() throws -> Double? { try World.readPlayer(from: files)?.contents["Pos"]?[0]?.double }
            #expect(try x() == nil)
            try Fixtures.writeGzippedNBT(player(x: 7), to: files[1])
            #expect(try x() == 7)
            try Fixtures.writeGzippedNBT(player(x: 3), to: files[0])
            #expect(try x() == 3)
            try Fixtures.write([1, 2, 3], to: files[0])
            #expect(throws: (any Error).self) { try x() }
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
