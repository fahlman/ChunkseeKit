import Foundation
import Testing
import ChunkseeKit
import ChunkseeKitTestSupport

@Suite struct GameTagTests {
    @Test func anyRegistryKeepsNestedIDsOptionalDeclarationsAndFirstOccurrence() throws {
        for registry in ["block", "item", "worldgen/biome", "worldgen/structure", "point_of_interest_type", "entity_type", "custom/new_registry"] {
            let jar = try assets([
                tag(registry, "test:child", ["test:first", ["id": "test:optional", "required": false]]),
                tag(registry, "test:root", ["#test:child", "test:second", "test:first", "test:optional"])
            ])
            let result = try #require(try jar.tag("test:root", in: registry))
            #expect(result.members.map(\.id) == ["test:first", "test:optional", "test:second"])
            #expect(result.members.allSatisfy { $0.required })
            #expect(try jar.tag("test:child", in: "other:" + registry)?.members.last?.required == false)
        }
    }

    @Test func folderZipAndJarComposeAndReplaceWithoutATypeOrVersionList() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let jar = try assets([tag("block", "air", ["air", "test:new_air"])])
        try folder("low", root: root, entries: [tag("block", "air", ["test:pack_air", "air"])])
        try zip("high.zip", root: root, entries: [tag("block", "air", ["test:top_air"])])
        let world = try world(root, packs: ["vanilla", "file/low", "file/high.zip"])
        let before = try Data(contentsOf: root.appendingPathComponent("level.dat"))
        #expect(try world.tags(for: ["air"], in: "block", assets: jar)["minecraft:air"]?.members.map(\.id)
            == ["minecraft:air", "test:new_air", "test:pack_air", "test:top_air"])
        try zip("high.zip", root: root, entries: [tag("block", "air", ["test:replacement"], replace: true)])
        #expect(try world.tags(for: ["air"], in: "block", assets: jar)["minecraft:air"]?.members.map(\.id) == ["test:replacement"])
        #expect(try Data(contentsOf: root.appendingPathComponent("level.dat")) == before)
    }

    @Test func replacementDoesNotNeedLowerSourcesButAdditionsDo() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        try folder("known", root: root, entries: [tag("item", "test:replace", [], replace: true),
                                                   tag("item", "test:add", ["test:item"])])
        let world = try world(root, packs: ["vanilla", "experiment", "file/known"])
        for jar in [nil, try assets([], version: 123)] {
            let tags = try world.tags(for: ["test:replace", "test:add"], in: "item", assets: jar)
            #expect(tags["test:replace"]?.members == [] && tags["test:add"] == nil)
        }
        let disabled = try self.world(root, packs: [])
        #expect(try disabled.tags(for: ["test:replace"], in: "item", assets: nil).isEmpty)
    }

    @Test func selectedJarSuppliesResourcesForOlderNewerAndUnlabeledSaves() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        try folder("override", root: root, entries: [tag("block", "air", ["test:pack_air"])])
        for savedVersion in [nil, 1, 5023, 999999] as [Int32?] {
            let world = try world(root, packs: ["vanilla", "file/override"], version: savedVersion)
            let file = root.appendingPathComponent("level.dat"), before = try Data(contentsOf: file)
            for jarVersion in [1, 5023, 999999] {
                let jar = try assets([tag("block", "air", ["test:game_air"])], version: jarVersion)
                let result = try world.tags(for: ["air", "test:missing"], in: "block", assets: jar)
                #expect(result["minecraft:air"]?.members.map(\.id) == ["test:game_air", "test:pack_air"])
                #expect(result["test:missing"] == nil)
            }
            #expect(try world.tags(for: ["air"], in: "block", assets: nil).isEmpty)
            #expect(world.level.dataVersion == savedVersion.map(Int.init))
            #expect(try Data(contentsOf: file) == before)
        }
    }

    /// Fluid identity is a generated code fact from the latest release, which saves every water
    /// level as minecraft:water. So a pack that replaces the water tag with only that ID includes
    /// flowing water over either game's base tag, as does the vanilla bubble_column_can_occupy
    /// tag, even though an older game left those levels out. A pack naming only the old flowing
    /// ID includes none (#217).
    @Test func fluidTagsCoverEveryLevelOverEitherGamesBaseTag() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let bubbles = try tag("fluid", "bubble_column_can_occupy", ["water"])
        let olderJar = try assets([tag("fluid", "water", ["water", "flowing_water"]),
                                   tag("fluid", "lava", ["lava", "flowing_lava"]), bubbles])
        let newerJar = try assets([tag("fluid", "water", ["water"]), tag("fluid", "lava", ["lava"]), bubbles])
        try folder("only_source", root: root, entries: [tag("fluid", "water", ["water"], replace: true),
                                                        tag("fluid", "lava", ["lava"], replace: true)])
        try folder("only_flowing", root: root, entries: [tag("fluid", "water", ["flowing_water"], replace: true)])
        let ids: Set<String> = ["water", "lava", "bubble_column_can_occupy"]
        for jar in [olderJar, newerJar] {
            let replaced = try world(root, packs: ["vanilla", "file/only_source"]).tags(for: ids, in: "fluid", assets: jar)
            let flowing = try world(root, packs: ["vanilla", "file/only_flowing"]).tags(for: ids, in: "fluid", assets: jar)
            for level in (0...15).map(String.init) {
                let water = BlockState("water", properties: ["level": level])
                let lava = BlockState("lava", properties: ["level": level])
                #expect(water.containsFluid(in: replaced["minecraft:water"]) == true, "level \(level)")
                #expect(lava.containsFluid(in: replaced["minecraft:lava"]) == true, "level \(level)")
                #expect(water.containsFluid(in: replaced["minecraft:bubble_column_can_occupy"]) == true, "level \(level)")
                #expect(water.containsFluid(in: flowing["minecraft:water"]) == false, "level \(level)")
            }
        }
    }

    /// Values from the 1.18.2 client jar, whose block tags are all in tags/blocks.
    private func olderLogTags() throws -> [TestZIP.Entry] {
        try [
            tag("blocks", "logs", ["#logs_that_burn", "#crimson_stems", "#warped_stems"]),
            tag("blocks", "logs_that_burn", ["#oak_logs"]),
            tag("blocks", "oak_logs", ["oak_log", "oak_wood", "stripped_oak_log", "stripped_oak_wood"]),
            tag("blocks", "crimson_stems", ["crimson_stem"]),
            tag("blocks", "warped_stems", ["warped_stem"]),
            tag("blocks", "diamond_ores", ["diamond_ore", "deepslate_diamond_ore"]),
        ]
    }

    @Test func olderGameReadsItsOwnTagFoldersThroughEveryPackAndReference() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let jar = try assets(olderLogTags())
        let logs = ["oak_log", "oak_wood", "stripped_oak_log", "stripped_oak_wood", "crimson_stem", "warped_stem"]
            .map { "minecraft:" + $0 }
        #expect(try jar.tag("logs", in: "block")?.members.map(\.id) == logs)
        #expect(try jar.tag("diamond_ores", in: "minecraft:block")?.members.count == 2)
        // That release declares no ores tag; its ore groups must not suggest one.
        #expect(try jar.tag("ores", in: "block") == nil)

        try folder("low", root: root, entries: [tag("blocks", "oak_logs", ["test:log"]), tag("blocks", "test:empty", []),
                                                tag("blocks", "test:broken", ["#test:absent"])])
        try zip("high.zip", root: root, entries: [tag("blocks", "crimson_stems", ["test:stem"], replace: true)])
        let tags = try world(root, packs: ["vanilla", "file/low", "file/high.zip"])
            .tags(for: ["logs", "test:empty", "test:broken", "test:absent"], in: "block", assets: jar)
        #expect(tags["minecraft:logs"]?.members.map(\.id) == Array(logs.prefix(4)) + ["test:log", "test:stem", "minecraft:warped_stem"])
        #expect(tags["test:empty"]?.members == [])
        #expect(tags["test:broken"] == nil && tags["test:absent"] == nil)
    }

    @Test func theGameChoosesOneSpellingForAPackHoldingBoth() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        for (current, older) in [("block", "blocks"), ("entity_type", "entity_types"), ("fluid", "fluids"),
                                 ("game_event", "game_events"), ("item", "items")] {
            try folder("both", root: root, entries: [tag(current, "test:tag", ["test:current"], replace: true),
                                                     tag(older, "test:tag", ["test:older"], replace: true),
                                                     tag(older, "test:older_only", ["test:older"], replace: true)])
            // The jar's own packs needn't be enabled, or tag this registry, to show its spelling.
            for packs in [["vanilla", "file/both"], ["file/both"]] {
                let world = try world(root, packs: packs)
                func read(_ jar: GameAssets?) throws -> [String: [String]] {
                    try world.tags(for: ["test:tag", "test:older_only"], in: current, assets: jar)
                        .mapValues { $0.members.map(\.id) }
                }
                for folder in ["blocks", "items"] {
                    #expect(try read(assets([tag(folder, "test:game", [])]))
                            == ["test:tag": ["test:older"], "test:older_only": ["test:older"]])
                }
                // A current game, a jar without evidence and no jar all keep the current names.
                for jar in [try assets([tag("block", "test:game", [])]), try assets([]), nil] {
                    #expect(try read(jar) == ["test:tag": ["test:current"]])
                }
            }
        }
    }

    @Test func onlyFilesThatCanBeTagsShowAGamesFolderNames() throws {
        // Neither an empty folder, a file that isn't JSON nor a name Minecraft can't use is a tag.
        let strays = { (folder: String) in
            ["", "README.txt", "Not A Tag.json", ".json"].map {
                TestZIP.Entry(path: "data/minecraft/tags/\(folder)/\($0)", text: $0.isEmpty ? "" : "{}")
            }
        }
        let older = try assets(olderLogTags() + strays("item") + strays("block"))
        #expect(try older.tag("crimson_stems", in: "block")?.members.map(\.id) == ["minecraft:crimson_stem"])

        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        try folder("both", root: root, entries: [tag("item", "test:tag", ["test:current"], replace: true),
                                                 tag("items", "test:tag", ["test:older"], replace: true)])
        let world = try world(root, packs: ["file/both"])
        #expect(try world.tags(for: ["test:tag"], in: "item", assets: assets(strays("blocks")))["test:tag"]?.members.map(\.id)
                == ["test:current"])
        // A tag file that can't be read still shows the name of its folder.
        let unreadable = try assets(olderLogTags() + [.init(path: "data/minecraft/tags/block/broken.json", text: "{")])
        #expect(try world.tags(for: ["test:tag"], in: "item", assets: unreadable)["test:tag"]?.members.map(\.id)
                == ["test:current"])
    }

    @Test func aJarThatChangesAfterOpeningKeepsItsFolderNames() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        try folder("both", root: root, entries: [tag("block", "test:tag", ["test:current"], replace: true),
                                                 tag("blocks", "test:tag", ["test:older"], replace: true),
                                                 tag("blocks", "test:added", ["test:older"])])
        let file = root.appendingPathComponent("game.jar")
        let entries = try [TestZIP.Entry(path: "version.json", text: #"{"id":"fixture","world_version":1}"#)] + olderLogTags()
        try Data(TestZIP.zip(entries)).write(to: file)
        let jar = try #require(try GameAssets(contentsOf: file))
        let handle = try FileHandle(forWritingTo: file)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data([0]))
        try handle.close()
        #expect(!jar.isUnchanged)
        for packs in [["vanilla", "file/both"], ["file/both"]] {
            let tags = try world(root, packs: packs).tags(for: ["test:tag", "test:added"], in: "block", assets: jar)
            #expect(tags["test:tag"]?.members.map(\.id) == ["test:older"])
            // Without a replacing layer, the changed jar's own files are still needed.
            #expect((tags["test:added"] == nil) == packs.contains("vanilla"))
        }
        #expect(try jar.tag("logs", in: "block") == nil)
    }

    @Test func registriesNeverRenamedKeepTheirFolderUnderAnOlderGame() throws {
        let jar = try assets(olderLogTags() + [tag("worldgen/biome", "is_forest", ["forest"]),
                                               tag("point_of_interest_type", "village", ["meeting"])])
        #expect(try jar.tag("is_forest", in: "worldgen/biome")?.members.map(\.id) == ["minecraft:forest"])
        #expect(try jar.tag("village", in: "point_of_interest_type")?.members.map(\.id) == ["minecraft:meeting"])
    }

    @Test func optionalMissingTagsAreSkippedButMalformedOrCyclicTagsStayUnknown() throws {
        let jar = try assets([
            tag("block", "test:optional", [["id": "#test:absent", "required": false], "test:real"]),
            tag("block", "test:required", ["#test:absent", "test:real"]),
            .init(path: "data/test/tags/block/bad.json", text: "invalid"),
            tag("block", "test:bad_parent", [["id": "#test:bad", "required": false]]),
            tag("block", "test:cycle", [["id": "#test:cycle", "required": false]]),
            tag("block", "test:empty", [])
        ])
        #expect(try jar.tag("test:optional", in: "block")?.members.map(\.id) == ["test:real"])
        for id in ["test:required", "test:bad", "test:bad_parent", "test:cycle", "test:absent"] {
            #expect(try jar.tag(id, in: "block") == nil)
        }
        #expect(try jar.tag("test:empty", in: "block")?.members == [])
    }

    @Test func malformedOverridesAndUnsafePathsDoNotExposeLowerTags() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let jar = try assets([tag("block", "test:root", ["test:good"])])
        try folder("bad", root: root, entries: [.init(path: "data/test/tags/block/root.json", text: "invalid")])
        let world = try world(root, packs: ["vanilla", "file/bad"])
        #expect(try world.tags(for: ["test:root"], in: "block", assets: jar).isEmpty)
        for registry in ["../block", "block/..", "block//child", "Bad Registry", ""] {
            #expect(try jar.tag("test:root", in: registry) == nil)
        }
        for id in ["test:../root", "test:root/..", "test:", "test:root//leaf"] {
            #expect(try jar.tag(id, in: "block") == nil)
        }
    }

    @Test func directMemberIdentifiersArePreservedWithoutOpeningThemAsPaths() throws {
        let jar = try assets([tag("entity_type", "test:unusual", ["test:../declared", "test:nested//declared"])])
        #expect(try jar.tag("test:unusual", in: "entity_type")?.members.map(\.id)
                == ["test:../declared", "test:nested//declared"])
    }

    @Test func deepWideAndCorruptInputsRemainUnavailable() throws {
        var entries = try [tag("block", "test:wide", Array(repeating: "air", count: 4097))]
        for depth in 0...64 {
            entries.append(try tag("block", "test:depth\(depth)", [depth == 64 ? "air" : "#test:depth\(depth + 1)"]))
        }
        var corrupt = try tag("block", "test:corrupt", ["air"])
        corrupt.wrongCRC = true
        let jar = try assets(entries + [corrupt])
        for id in ["test:wide", "test:depth0", "test:corrupt"] { #expect(try jar.tag(id, in: "block") == nil) }
    }

    @Test func cancellationPropagatesBeforeReading() async throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let world = try world(root, packs: ["vanilla"])
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try world.tags(for: ["air"], in: "block", assets: nil)
        }
        await #expect(throws: CancellationError.self) { try await task.value }
    }

    private func tag(_ registry: String, _ id: String, _ values: [Any], replace: Bool = false) throws -> TestZIP.Entry {
        let identifier = Identifier(id)!
        let data = try JSONSerialization.data(withJSONObject: ["values": values, "replace": replace])
        return .init(path: "data/\(identifier.namespace)/tags/\(registry)/\(identifier.path).json", text: String(decoding: data, as: UTF8.self))
    }

    private func assets(_ entries: [TestZIP.Entry], version: Int = 999_999) throws -> GameAssets {
        let bytes = try TestZIP.zip([.init(path: "version.json", text: "{\"id\":\"future\",\"world_version\":\(version)}")] + entries)
        return try #require(GameAssets(data: Data(bytes)))
    }

    private func folder(_ name: String, root: URL, entries: [TestZIP.Entry]) throws {
        let folder = root.appendingPathComponent("datapacks/\(name)")
        for entry in [TestZIP.Entry(path: "pack.mcmeta", text: "{\"pack\":{\"description\":\"Fixture\"}}" )] + entries {
            try Fixtures.write(Array(entry.text.utf8), to: folder.appendingPathComponent(entry.path))
        }
    }

    private func zip(_ name: String, root: URL, entries: [TestZIP.Entry]) throws {
        let metadata = TestZIP.Entry(path: "pack.mcmeta", text: "{\"pack\":{\"description\":\"Fixture\"}}")
        try Fixtures.write(TestZIP.zip([metadata] + entries), to: root.appendingPathComponent("datapacks/\(name)"))
    }

    private func world(_ root: URL, packs: [String], version: Int32? = 999_999) throws -> World {
        var fields: [String: NBT] = ["DataPacks": .compound(["Enabled": .list(packs.map(NBT.string))])]
        fields["DataVersion"] = version.map(NBT.int)
        try Fixtures.writeGzippedNBT(.compound(["Data": .compound(fields)]), to: root.appendingPathComponent("level.dat"))
        return try World(contentsOf: root)
    }
}
