import ChunkseeKit
import ChunkseeKitTestSupport
import Foundation
import Testing

/// The game keeps the previous save of `level.dat` and of each player beside the current one, and
/// reads it when the current file is missing or damaged.
@Suite struct BackedUpFileTests {
    private static let damaged = Array("not NBT".utf8)
    private static let player = UUID(uuidString: "06D119DA-BC79-410F-8F7B-062CE442A86D")!

    private func level(_ name: String) -> NBT { .compound(["Data": .compound(["LevelName": .string(name)])]) }

    private func position(x: Double) -> NBT {
        .compound(["Dimension": .string("minecraft:overworld"), "Pos": .list([.double(x), .double(64), .double(0)])])
    }

    private func withWorld(_ body: (URL) throws -> Void) throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let world = root.appendingPathComponent("saves/World")
        try FileManager.default.createDirectory(at: world, withIntermediateDirectories: true)
        try body(world)
    }

    @Test(arguments: [true, false])
    func aWorldOpensFromItsPreviousSave(isDamaged: Bool) throws {
        try withWorld { world in
            if isDamaged { try Fixtures.write(Self.damaged, to: world.appendingPathComponent("level.dat")) }
            try Fixtures.writeGzippedNBT(level("Previous"), to: world.appendingPathComponent("level.dat_old"))
            #expect(try World(contentsOf: world).level.name == "Previous")
            #expect(World.saved(under: world.deletingLastPathComponent()).map(\.lastPathComponent) == ["World"])
        }
    }

    @Test func aReadableWorldIgnoresItsPreviousSave() throws {
        try withWorld { world in
            try Fixtures.writeGzippedNBT(level("Current"), to: world.appendingPathComponent("level.dat"))
            try Fixtures.writeGzippedNBT(level("Previous"), to: world.appendingPathComponent("level.dat_old"))
            #expect(try World(contentsOf: world).level.name == "Current")
        }
    }

    @Test func aWorldWithNoReadableCopyStillFails() throws {
        try withWorld { world in
            #expect(throws: WorldError.missingLevelDat) { try World(contentsOf: world) }
            #expect(World.saved(under: world.deletingLastPathComponent()).isEmpty)
            for name in ["level.dat", "level.dat_old"] {
                try Fixtures.write(Self.damaged, to: world.appendingPathComponent(name))
            }
            #expect(throws: NBTError.self) { try World(contentsOf: world) }
        }
    }

    @Test(arguments: [true, false])
    func aPlayerIsReadFromTheirPreviousSaveWithItsDate(isDamaged: Bool) throws {
        try withWorld { url in
            try Fixtures.writeGzippedNBT(level("World"), to: url.appendingPathComponent("level.dat"))
            let file = url.appendingPathComponent("players/data/\(Self.player.uuidString.lowercased()).dat")
            let backup = file.deletingLastPathComponent().appendingPathComponent(file.lastPathComponent + "_old")
            if isDamaged { try Fixtures.write(Self.damaged, to: file) }
            try Fixtures.writeGzippedNBT(position(x: 7), to: backup)
            let saved = Date(timeIntervalSince1970: 1_700_000_000)
            try FileManager.default.setAttributes([.modificationDate: saved], ofItemAtPath: backup.path)

            let world = try World(contentsOf: url)
            #expect(world.playerUUIDs() == [Self.player])
            let players = world.players()
            #expect(players.map(\.uuid) == [Self.player] && players.first?.position?.x == 7)
            #expect(players.first?.lastSaved == saved)
            #expect(try world.playerData(Self.player)?["Pos"]?[0]?.double == 7)
        }
    }

    @Test func aPlayerWithNoReadableCopyIsSkippedAndTheRestStay() throws {
        try withWorld { url in
            try Fixtures.writeGzippedNBT(level("World"), to: url.appendingPathComponent("level.dat"))
            let folder = url.appendingPathComponent("players/data"), other = UUID()
            for suffix in [".dat", ".dat_old"] {
                try Fixtures.write(Self.damaged, to: folder.appendingPathComponent(Self.player.uuidString.lowercased() + suffix))
            }
            try Fixtures.writeGzippedNBT(position(x: 3), to: folder.appendingPathComponent(other.uuidString.lowercased() + ".dat"))

            let world = try World(contentsOf: url)
            #expect(world.players().map(\.uuid) == [other])
            #expect(throws: NBTError.self) { try world.playerData(Self.player) }
        }
    }
}
