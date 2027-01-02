import Foundation
import ChunkseeKitTestSupport
import Testing
@testable import ChunkseeKit

@Suite struct WorldInfoTests {
    @Test func modernDataFiles() throws {
        let dir = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        try Fixtures.writeGzippedNBT(.compound(["Data": .compound([
            "LevelName": .string("New"), "WasModded": .byte(1), "ServerBrands": .list([.string("vanilla"), .string("fabric")]),
            "DataPacks": .compound(["Enabled": .list([.string("vanilla")]), "Disabled": .list([.string("trade_rebalance")])]),
        ])]), to: dir.appendingPathComponent("level.dat"))
        func data(_ path: String, _ contents: [String: NBT]) throws {
            try Fixtures.writeGzippedNBT(.compound(["DataVersion": .int(5023), "data": .compound(contents)]), to: dir.appendingPathComponent(path))
        }
        try data("data/minecraft/game_rules.dat", ["minecraft:keep_inventory": .byte(1), "minecraft:random_tick_speed": .int(3)])
        try data("data/minecraft/wandering_trader.dat", ["spawn_delay": .int(20_400), "spawn_chance": .int(75)])
        try data("data/minecraft/weather.dat", ["raining": .byte(1), "thundering": .byte(0), "rain_time": .int(100), "thunder_time": .int(200), "clear_weather_time": .int(0)])
        try data("data/minecraft/world_clocks.dat", ["minecraft:overworld": .compound(["total_ticks": .long(318_388_245)])])
        try data("dimensions/minecraft/overworld/data/minecraft/world_border.dat", ["center_x": .double(10), "center_z": .double(-20), "size": .double(5000),
                                                                                  "lerp_target": .double(5000), "lerp_time": .long(0)])
        try data("dimensions/minecraft/the_end/data/minecraft/ender_dragon_fight.dat", ["dragon_killed": .byte(1), "previously_killed": .byte(1),
                                                                                       "needs_state_scanning": .byte(0),
                                                                                       "gateways": .list((0..<19).map { NBT.int(Int32($0)) })])
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("dimensions/minecraft/overworld/region"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("dimensions/minecraft/the_end/region"), withIntermediateDirectories: true)

        let world = try World(contentsOf: dir)
        #expect(world.level.wasModded && world.level.serverBrands == ["vanilla", "fabric"] && world.level.disabledDataPacks == ["trade_rebalance"])
        #expect(try world.gameRules() == ["minecraft:keep_inventory": .bool(true), "minecraft:random_tick_speed": .int(3)])
        #expect(try world.weather() == Weather(isRaining: true, isThundering: false, rainTime: 100, thunderTime: 200, clearTime: 0))
        #expect(try world.dayTime() == 318_388_245)
        #expect(try world.wanderingTrader() == WanderingTraderTimer(spawnDelay: 20_400, spawnChance: 75))
        let overworld = try #require(world.dimension("overworld"))
        let border = try #require(try world.worldBorder(of: overworld))
        #expect(border.centerX == 10 && border.centerZ == -20 && border.size == 5000 && border.isLimited)
        #expect(try world.enderDragonFight() == EnderDragonFight(dragonKilled: true, previouslyKilled: true, remainingGateways: 19,
                                                                 needsStateScanning: false))
        #expect(try world.enderDragonFight()?.isDefeated == true)
        #expect(try world.enderDragonFight()?.exitPortal == nil)
    }

    @Test func olderLevelDatFields() throws {
        let dir = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        try Fixtures.writeGzippedNBT(.compound(["Data": .compound([
            "LevelName": .string("Old"),
            "GameRules": .compound(["keepInventory": .string("false"), "randomTickSpeed": .string("3"), "odd": .string("x")]),
            "raining": .byte(0), "thundering": .byte(1), "rainTime": .int(5), "thunderTime": .int(6), "DayTime": .long(6000), "WanderingTraderSpawnDelay": .int(24_000), "WanderingTraderSpawnChance": .int(25),
            "BorderSize": .double(60_000_000), "BorderCenterX": .double(0), "BorderCenterZ": .double(0),
            "DragonFight": .compound(["DragonKilled": .byte(0), "PreviouslyKilled": .byte(0), "Gateways": .list((0..<20).map { NBT.int(Int32($0)) })]),
        ])]), to: dir.appendingPathComponent("level.dat"))
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("region"), withIntermediateDirectories: true)

        let world = try World(contentsOf: dir)
        #expect(try world.gameRules() == ["keepInventory": .bool(false), "randomTickSpeed": .int(3)])
        #expect(try world.weather()?.isThundering == true)
        #expect(try world.dayTime() == 6000)
        #expect(try world.wanderingTrader() == WanderingTraderTimer(spawnDelay: 24_000, spawnChance: 25))
        let overworld = try #require(world.dimension("overworld"))
        let border = try #require(try world.worldBorder(of: overworld))
        #expect(!border.isLimited)
        #expect(try world.enderDragonFight()?.remainingGateways == 20)
        #expect(try world.enderDragonFight()?.needsStateScanning == true)   // missing means not yet checked, as in the game
        #expect(!world.level.wasModded && world.level.serverBrands.isEmpty)
    }

    /// The newest place that holds rules is the only one that counts, whatever older ones still say.
    @Test func theNewestPlaceForGameRulesWins() throws {
        let dir = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        func saveLevel(_ rules: [String: NBT]) throws -> World {
            try Fixtures.writeGzippedNBT(.compound(["Data": .compound(rules)]), to: dir.appendingPathComponent("level.dat"))
            return try World(contentsOf: dir)
        }
        let oldest = NBT.compound(["keepInventory": .string("true"), "randomTickSpeed": .string("1")])
        let inLevel = NBT.compound(["minecraft:keep_inventory": .byte(1), "minecraft:random_tick_speed": .int(2)])
        let file = dir.appendingPathComponent("data/minecraft/game_rules.dat")
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Fixtures.writeGzippedNBT(.compound(["data": .compound(["minecraft:random_tick_speed": .int(3)])]), to: file)
        #expect(try saveLevel(["GameRules": oldest, "game_rules": inLevel]).gameRules() == ["minecraft:random_tick_speed": .int(3)])
        try FileManager.default.removeItem(at: file)
        #expect(try saveLevel(["GameRules": oldest, "game_rules": inLevel]).gameRules()
            == ["minecraft:keep_inventory": .bool(true), "minecraft:random_tick_speed": .int(2)])
        #expect(try saveLevel(["GameRules": oldest]).gameRules() == ["keepInventory": .bool(true), "randomTickSpeed": .int(1)])
    }

    /// 1.21.11 (data version 4671) renamed the rules but didn't yet give them their own file.
    @Test func gameRulesInLevelDatUnderTheirCurrentNames() throws {
        let dir = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        try Fixtures.writeGzippedNBT(.compound(["Data": .compound([
            "DataVersion": .int(4671),
            "game_rules": .compound(["minecraft:keep_inventory": .byte(1), "minecraft:random_tick_speed": .int(3)]),
        ])]), to: dir.appendingPathComponent("level.dat"))
        #expect(try World(contentsOf: dir).gameRules()
            == ["minecraft:keep_inventory": .bool(true), "minecraft:random_tick_speed": .int(3)])
    }

    /// Names and tag types as 1.18.2 writes them: both warnings are doubles, in blocks and seconds.
    @Test func olderBorderKeepsCustomWarningsAndMovement() throws {
        let border = try #require(try border(level: [
            "BorderCenterX": .double(100), "BorderCenterZ": .double(-50), "BorderSize": .double(2000),
            "BorderSizeLerpTarget": .double(500), "BorderSizeLerpTime": .long(300_000), "BorderDamagePerBlock": .double(0.5),
            "BorderSafeZone": .double(8), "BorderWarningBlocks": .double(12), "BorderWarningTime": .double(30),
        ]))
        #expect(border.centerX == 100 && border.centerZ == -50 && border.size == 2000 && border.targetSize == 500)
        #expect(border.lerpTime == 300_000 && border.damagePerBlock == 0.5 && border.safeZone == 8)
        #expect(border.warningBlocks == 12 && border.warningTime == 600)
    }

    /// The same field name held seconds before the game's warning-time upgrade and ticks after it.
    @Test(arguments: [(4656, 600), (4657, 30), (5023, 30), (nil, 600)] as [(Int32?, Int)])
    func borderWarningTimeFollowsTheVersionThatSavedIt(version: Int32?, ticks: Int) throws {
        let border = try #require(try border(version: version, file: [
            "center_x": .double(0), "center_z": .double(0), "size": .double(2000), "lerp_target": .double(500),
            "lerp_time": .long(6000), "damage_per_block": .double(0.2), "safe_zone": .double(5),
            "warning_blocks": .int(9), "warning_time": .int(30),
        ]))
        #expect(border.warningTime == ticks && border.warningBlocks == 9)
        #expect(border.lerpTime == 6000 && border.targetSize == 500)
    }

    @Test func missingBorderSettingsUseTheGamesInitialOnes() throws {
        for border in [try border(level: ["BorderSize": .double(2000)]), try border(file: ["size": .double(2000)])] {
            let border = try #require(border)
            #expect(border.size == 2000 && border.targetSize == 2000 && border.lerpTime == 0)
            #expect(border.centerX == 0 && border.centerZ == 0 && border.damagePerBlock == 0.2 && border.safeZone == 5)
            #expect(border.warningBlocks == 5 && border.warningTime == 300)
        }
        #expect(try border(level: [:]) == nil)
    }

    /// `applyInitialSettings` starts a movement only with time left. Otherwise the border has its own size, whatever target was saved.
    @Test(arguments: [(nil, 2000), (0, 2000), (-1, 2000), (6000, 500)] as [(Int64?, Double)])
    func aBorderMovesOnlyWhileTimeIsLeft(time: Int64?, target: Double) throws {
        var old: [String: NBT] = ["BorderSize": .double(2000), "BorderSizeLerpTarget": .double(500)]
        var current: [String: NBT] = ["size": .double(2000), "lerp_target": .double(500)]
        old["BorderSizeLerpTime"] = time.map(NBT.long)
        current["lerp_time"] = time.map(NBT.long)
        for border in [try border(level: old), try border(file: current)] {
            let border = try #require(border)
            #expect(border.size == 2000 && border.targetSize == target && border.lerpTime == (target == 500 ? 6000 : 0))
        }
    }

    /// `LegacyWorldBorderFix` keeps the settings that are there and gives the missing size its default.
    @Test func anOlderBorderWithoutASizeKeepsItsOtherSettings() throws {
        let level: [String: NBT] = ["BorderCenterX": .double(800), "BorderSizeLerpTarget": .double(500), "BorderSizeLerpTime": .long(6000),
                                    "BorderWarningBlocks": .double(12), "BorderWarningTime": .double(30)]
        let nether = try #require(try border(level: level, dimension: "DIM-1"))
        #expect(nether.size == WorldBorder.defaultSize && nether.centerX == 100 && nether.centerZ == 0)
        #expect(nether.targetSize == 500 && nether.lerpTime == 6000 && nether.warningBlocks == 12 && nether.warningTime == 600)
        #expect(try border(level: ["BorderSize": .string("damaged")]) == nil)
    }

    /// `LegacyWorldBorderFix` writes a target of 0 for a save without one. The converted borders are what it makes of these.
    @Test(arguments: [(2000, 6000, 0), (nil, 6000, 0), (2000, 0, 2000), (nil, 0, WorldBorder.defaultSize)] as [(Double?, Int64, Double)])
    func anOlderBorderWithoutATargetReadsTheSameAfterTheUpgrade(size: Double?, time: Int64, target: Double) throws {
        var original: [String: NBT] = ["BorderSizeLerpTime": .long(time)]
        original["BorderSize"] = size.map(NBT.double)
        let saved = size ?? WorldBorder.defaultSize
        let converted: [String: NBT] = [
            "center_x": .double(0), "center_z": .double(0), "size": .double(saved), "lerp_target": .double(0),
            "lerp_time": .long(time), "damage_per_block": .double(0.2), "safe_zone": .double(5),
            "warning_blocks": .int(5), "warning_time": .int(15),
        ]
        let before = try #require(try border(level: original))
        #expect(before.size == saved && before.targetSize == target && before.lerpTime == Int(time))
        #expect(try border(version: 4544, file: converted) == before)
        #expect(try border(version: 4544, file: converted, isFlat: true) == before)
    }

    /// The game never saves today's format without a target, so this one is damaged. Nothing says that it closes towards 0.
    @Test(arguments: [(2000, 2000), (nil, WorldBorder.defaultSize)] as [(Double?, Double)])
    func aDamagedCurrentBorderWithoutATargetStaysItsSize(size: Double?, target: Double) throws {
        var file: [String: NBT] = ["center_x": .double(8), "lerp_time": .long(6000)]
        file["size"] = size.map(NBT.double)
        let border = try #require(try border(file: file))
        #expect(border.size == target && border.targetSize == target && border.lerpTime == 6000)
    }

    /// All three dimensions shared the border in `level.dat`; only its center was scaled, in the Nether.
    @Test func aSharedBordersCenterFollowsTheNethersScale() throws {
        let level: [String: NBT] = ["BorderCenterX": .double(800), "BorderCenterZ": .double(-1600), "BorderSize": .double(2000)]
        let overworld = try #require(try border(level: level))
        #expect(overworld.centerX == 800 && overworld.centerZ == -1600 && overworld.size == 2000)
        let nether = try #require(try border(level: level, dimension: "DIM-1"))
        #expect(nether.centerX == 100 && nether.centerZ == -200 && nether.size == 2000 && nether.targetSize == 2000)
        let end = try #require(try border(level: level, dimension: "DIM1"))
        #expect(end == overworld)
    }

    /// The last releases before 26.1 gave each dimension a flat file, already in its own coordinates.
    @Test(arguments: ["", "DIM-1", "DIM1"])
    func aFlatBorderFileBelongsToItsDimension(folder: String) throws {
        let border = try #require(try border(
            level: ["BorderCenterX": .double(1), "BorderSize": .double(9)], version: 4671,
            file: ["center_x": .double(120), "center_z": .double(-8), "size": .double(640), "warning_time": .int(300)],
            dimension: folder, isFlat: true))
        #expect(border.centerX == 120 && border.centerZ == -8 && border.size == 640 && border.warningTime == 300)
    }

    /// A damaged number has no whole block to show. The rest of the summary still comes.
    @Test(arguments: [(120.9, 640, "640 blocks around 120, -8"), (1e300, 640, "640 blocks around ?, -8"), (.nan, 640, "640 blocks around ?, -8"),
                      (120, -.infinity, "? blocks around 120, -8")] as [(Double, Double, String)])
    func aSummaryShowsWhatItCanOfADamagedBorder(center: Double, size: Double, text: String) throws {
        let dir = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        _ = try writeBorder(to: dir, version: 4671, file: ["center_x": .double(center), "center_z": .double(-8), "size": .double(size)],
                            dimension: "DIM-1", isFlat: true)
        let result = try Fixtures.runCLI(dir, command: "summary")
        #expect(result.status == 0 && result.output.contains("minecraft:the_nether: 0 region files, border \(text)\n"), "\(result.output)")
        #expect(result.output.contains("Players with data:"))
    }

    /// `dimension` is an older layout's folder. A file goes in the current layout unless it `isFlat`.
    private func border(level: [String: NBT] = [:], version: Int32? = 5023, file: [String: NBT]? = nil,
                        dimension: String = "", isFlat: Bool = false) throws -> WorldBorder? {
        let dir = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        let id = try writeBorder(to: dir, level: level, version: version, file: file, dimension: dimension, isFlat: isFlat)
        let world = try World(contentsOf: dir)
        return try world.worldBorder(of: #require(world.dimension(id)))
    }

    /// Returns the ID of the dimension that has it.
    private func writeBorder(to dir: URL, level: [String: NBT] = [:], version: Int32?, file: [String: NBT]?,
                             dimension: String, isFlat: Bool) throws -> String {
        try Fixtures.writeGzippedNBT(.compound(["Data": .compound(level)]), to: dir.appendingPathComponent("level.dat"))
        let id = ["DIM-1": "the_nether", "DIM1": "the_end"][dimension] ?? "overworld"
        var folder = dimension
        if let file {
            if !isFlat { folder = "dimensions/minecraft/\(id)" }
            var root: [String: NBT] = ["data": .compound(file)]
            root["DataVersion"] = version.map(NBT.int)
            try Fixtures.writeGzippedNBT(.compound(root), to: dir.appendingPathComponent(folder)
                .appendingPathComponent(isFlat ? "data/world_border.dat" : "data/minecraft/world_border.dat"))
        }
        try FileManager.default.createDirectory(at: dir.appendingPathComponent(folder).appendingPathComponent("region"),
                                                withIntermediateDirectories: true)
        return id
    }

    /// Ryan's Realm's real file: nobody has been to the End, yet both kill flags are set. The game
    /// hasn't checked the End, so they aren't a kill.
    @Test func anUncheckedFightIsNotADefeat() throws {
        let dir = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        try Fixtures.writeGzippedNBT(.compound(["Data": .compound(["LevelName": .string("Realm"), "DataVersion": .int(5023)])]),
                                     to: dir.appendingPathComponent("level.dat"))
        try Fixtures.writeGzippedNBT(.compound(["DataVersion": .int(4772), "data": .compound([
            "dragon_killed": .byte(1), "previously_killed": .byte(1), "needs_state_scanning": .byte(1),
            "exit_portal_location": .intArray([0, 63, 0]),
            "gateways": .list((0..<20).map { NBT.int(Int32($0)) }),
        ])]), to: dir.appendingPathComponent("dimensions/minecraft/the_end/data/minecraft/ender_dragon_fight.dat"))
        for folder in ["overworld", "the_end"] {
            try FileManager.default.createDirectory(at: dir.appendingPathComponent("dimensions/minecraft/\(folder)/region"),
                                                    withIntermediateDirectories: true)
        }
        let fight = try #require(try World(contentsOf: dir).enderDragonFight())
        #expect(fight.needsStateScanning && fight.previouslyKilled && !fight.isDefeated && fight.remainingGateways == 20)
        #expect(fight.exitPortal == BlockPosition(blockX: 0, blockY: 63, blockZ: 0))
    }

    /// A world from before the game saved the check: its kill stays unconfirmed until the game
    /// checks the End, which can confirm it from the exit portal.
    @Test func anOldKillIsUnconfirmedUntilChecked() throws {
        let dir = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        try Fixtures.writeGzippedNBT(.compound(["Data": .compound([
            "LevelName": .string("Old"),
            "DragonFight": .compound(["DragonKilled": .byte(1), "PreviouslyKilled": .byte(1), "Gateways": .list((0..<19).map { NBT.int(Int32($0)) }),
                                      "ExitPortalLocation": .compound(["X": .int(0), "Y": .int(58), "Z": .int(0)])]),
        ])]), to: dir.appendingPathComponent("level.dat"))
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("region"), withIntermediateDirectories: true)
        let fight = try #require(try World(contentsOf: dir).enderDragonFight())
        #expect(fight.needsStateScanning && fight.previouslyKilled && !fight.isDefeated && fight.remainingGateways == 19)
        #expect(fight.exitPortal == BlockPosition(blockX: 0, blockY: 58, blockZ: 0))
    }
}
