import ChunkseeKit
import ChunkseeKitTestSupport
import Foundation
import Testing

/// The game keeps the previous save of `level.dat` and of each player beside the current one, and
/// reads it when the current file is missing or damaged.
@Suite struct BackedUpFileTests {
    /// What can be in place of a good file: nothing, bytes that aren't NBT, or NBT that isn't what the
    /// file should hold.
    enum Damage: CaseIterable {
        case missing, notNBT, listRoot, emptyRoot, dataIsNotACompound

        static let worlds = allCases
        /// A player file has no required entries, so any compound is a player.
        static let players: [Damage] = [.missing, .notNBT, .listRoot]

        func write(to url: URL) throws {
            switch self {
            case .missing: break
            case .notNBT: try Fixtures.write(Array("not NBT".utf8), to: url)
            case .listRoot: try Fixtures.writeGzippedNBT(.list([.string("not a compound")]), to: url)
            case .emptyRoot: try Fixtures.writeGzippedNBT(.compound([:]), to: url)
            case .dataIsNotACompound: try Fixtures.writeGzippedNBT(.compound(["Data": .string("damaged")]), to: url)
            }
        }
    }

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

    /// Writes a readable player file with its own date.
    private func writePlayer(x: Double, saved: TimeInterval, to url: URL) throws -> Date {
        try Fixtures.writeGzippedNBT(position(x: x), to: url)
        let date = Date(timeIntervalSince1970: saved)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
        return date
    }

    private func playerFiles(in world: URL, folder: String = "players/data",
                             _ uuid: UUID = Self.player) -> (current: URL, previous: URL) {
        let file = world.appendingPathComponent("\(folder)/\(uuid.uuidString.lowercased()).dat")
        return (file, file.deletingLastPathComponent().appendingPathComponent(file.lastPathComponent + "_old"))
    }

    @Test(arguments: Damage.worlds)
    func aWorldOpensFromItsPreviousSave(_ damage: Damage) throws {
        try withWorld { world in
            try damage.write(to: world.appendingPathComponent("level.dat"))
            try Fixtures.writeGzippedNBT(level("Previous"), to: world.appendingPathComponent("level.dat_old"))
            #expect(try World(contentsOf: world).level.name == "Previous")
            #expect(World.saved(under: world.deletingLastPathComponent()).map(\.lastPathComponent) == ["World"])
        }
    }

    @Test func aReadableWorldIgnoresItsPreviousSave() throws {
        try withWorld { world in
            // Every entry inside `Data` is optional, so a world that saved none is still the current one.
            for (current, name) in [(level("Current"), "Current"), (.compound(["Data": .compound([:])]), nil)] {
                try Fixtures.writeGzippedNBT(current, to: world.appendingPathComponent("level.dat"))
                try Fixtures.writeGzippedNBT(level("Previous"), to: world.appendingPathComponent("level.dat_old"))
                #expect(try World(contentsOf: world).level.name == name)
            }
        }
    }

    @Test func aWorldWithNoUsableCopyFailsWithItsCurrentFilesError() throws {
        try withWorld { world in
            let current = world.appendingPathComponent("level.dat"), previous = world.appendingPathComponent("level.dat_old")
            #expect(throws: WorldError.missingLevelDat) { try World(contentsOf: world) }
            #expect(World.saved(under: world.deletingLastPathComponent()).isEmpty)

            try Damage.notNBT.write(to: previous)
            for damage in [Damage.listRoot, .emptyRoot, .dataIsNotACompound] {
                try damage.write(to: current)
                #expect(throws: WorldError.invalidLevelDat) { try World(contentsOf: world) }
            }
            try Damage.notNBT.write(to: current)
            try Damage.emptyRoot.write(to: previous)
            #expect(throws: NBTError.self) { try World(contentsOf: world) }
        }
    }

    /// The file is there, but its contents aren't, so the world isn't one without a `level.dat`.
    @Test func aLinkWhoseTargetIsGoneIsNotAMissingLevelFile() throws {
        try withWorld { world in
            try FileManager.default.createSymbolicLink(at: world.appendingPathComponent("level.dat"),
                                                       withDestinationURL: world.appendingPathComponent("gone"))
            #expect(throws: CocoaError.self) { try World(contentsOf: world) }
            try Fixtures.writeGzippedNBT(level("Previous"), to: world.appendingPathComponent("level.dat_old"))
            #expect(try World(contentsOf: world).level.name == "Previous")
        }
    }

    @Test(arguments: Damage.players)
    func aPlayerIsReadFromTheirPreviousSaveWithItsDate(_ damage: Damage) throws {
        try withWorld { url in
            try Fixtures.writeGzippedNBT(level("World"), to: url.appendingPathComponent("level.dat"))
            let files = playerFiles(in: url)
            try damage.write(to: files.current)
            let saved = try writePlayer(x: 7, saved: 1_700_000_000, to: files.previous)

            let world = try World(contentsOf: url)
            #expect(world.playerUUIDs() == [Self.player])
            let players = world.players()
            #expect(players.map(\.uuid) == [Self.player] && players.first?.position?.x == 7)
            #expect(players.first?.lastSaved == saved)
            #expect(try world.playerData(Self.player)?["Pos"]?[0]?.double == 7)
        }
    }

    @Test func aReadablePlayerIgnoresTheirPreviousSave() throws {
        try withWorld { url in
            try Fixtures.writeGzippedNBT(level("World"), to: url.appendingPathComponent("level.dat"))
            let files = playerFiles(in: url)
            // The older copy has the later date, so only the file's name can decide.
            let saved = try writePlayer(x: 3, saved: 1_700_000_000, to: files.current)
            _ = try writePlayer(x: 7, saved: 1_800_000_000, to: files.previous)

            let world = try World(contentsOf: url)
            let players = world.players()
            #expect(players.map(\.position?.x) == [3] && players.first?.lastSaved == saved)
            #expect(try world.playerData(Self.player)?["Pos"]?[0]?.double == 3)
        }
    }

    @Test func aPlayerWithNoUsableCopyIsSkippedAndTheRestStay() throws {
        try withWorld { url in
            try Fixtures.writeGzippedNBT(level("World"), to: url.appendingPathComponent("level.dat"))
            let files = playerFiles(in: url), other = UUID()
            try Damage.listRoot.write(to: files.current)
            try Damage.notNBT.write(to: files.previous)
            _ = try writePlayer(x: 3, saved: 1_700_000_000, to: playerFiles(in: url, other).current)

            let world = try World(contentsOf: url)
            #expect(world.players().map(\.uuid) == [other])
            #expect(throws: NBTError.invalidRootTag(NBTTagType.list.rawValue)) { try world.playerData(Self.player) }
        }
    }

    /// Older singleplayer worlds also keep their player in `level.dat`. Both ways to read a player use
    /// it when no file of theirs is usable.
    @Test(arguments: ["players/data", "playerdata"], Damage.players)
    func anEmbeddedPlayerStandsInForUnusableFiles(folder: String, damage: Damage) throws {
        try withWorld { url in
            var embedded = try #require(position(x: 9).compound)
            embedded["UUID"] = Fixtures.uuidInts(Self.player)
            try Fixtures.writeGzippedNBT(.compound(["Data": .compound(["Player": .compound(embedded)])]),
                                         to: url.appendingPathComponent("level.dat"))
            let other = UUID()
            for uuid in [Self.player, other] {
                let files = playerFiles(in: url, folder: folder, uuid)
                try damage.write(to: files.current)
                try Damage.notNBT.write(to: files.previous)
            }

            let world = try World(contentsOf: url)
            #expect(world.players().map(\.uuid) == [Self.player] && world.players().first?.position?.x == 9)
            #expect(try world.playerData(Self.player)?["Pos"]?[0]?.double == 9)
            // The embedded record is someone else's, so this player's own file error stands.
            #expect(throws: NBTError.self) { try world.playerData(other) }
            #expect(try world.playerData(UUID()) == nil)
        }
    }
}
