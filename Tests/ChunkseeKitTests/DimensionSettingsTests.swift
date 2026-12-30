import Foundation
import ChunkseeKitTestSupport
import Testing
@testable import ChunkseeKit

@Suite struct DimensionSettingsTests {
    private func type(minY: Int32 = 0, height: Int32 = 256, logical: Int32 = 64) -> NBT {
        .compound(["min_y": .int(minY), "height": .int(height), "logical_height": .int(logical), "has_ceiling": .byte(1)])
    }

    private func noise(minY: Int32 = 0, height: Int32 = 128, seaLevel: NBT? = nil) -> NBT {
        var fields: [String: NBT] = ["noise": .compound(["min_y": .int(minY), "height": .int(height)])]
        fields["sea_level"] = seaLevel
        return .compound(fields)
    }

    private func definition(type: NBT, noise: NBT, generator: String = "minecraft:noise") -> NBT {
        .compound(["type": type, "generator": .compound(["type": .string(generator), "settings": noise])])
    }

    private func world(at root: URL, definitions: [String: NBT], packs: [String] = ["vanilla"],
                       version: Int32 = 5023, modern: Bool = true) throws -> World {
        let settings = NBT.compound(["dimensions": .compound(definitions)])
        var data: [String: NBT] = ["LevelName": .string("Generation Settings"), "DataVersion": .int(version),
                                  "DataPacks": .compound(["Enabled": .list(.string, packs.map(NBT.string))])]
        if modern {
            try Fixtures.writeGzippedNBT(.compound(["DataVersion": .int(version), "data": settings]),
                                        to: root.appendingPathComponent("data/minecraft/world_gen_settings.dat"))
        } else {
            data["WorldGenSettings"] = settings
        }
        try Fixtures.writeGzippedNBT(.compound(["Data": .compound(data)]), to: root.appendingPathComponent("level.dat"))
        return try World(contentsOf: root)
    }

    private func pack(_ name: String, at root: URL, id: String = "example:custom",
                      json: String = "{\"noise\":{\"min_y\":-64,\"height\":192}}",
                      metadata: String = "{\"pack\":{\"min_format\":121,\"max_format\":121,\"description\":\"Test\"}}") throws -> URL {
        let folder = root.appendingPathComponent("datapacks/" + name)
        try Fixtures.write(Array(metadata.utf8), to: folder.appendingPathComponent("pack.mcmeta"))
        let id = try #require(Identifier(id))
        let file = folder.appendingPathComponent("data/\(id.namespace)/worldgen/noise_settings/\(id.path).json")
        try Fixtures.write(Array(json.utf8), to: file)
        return file
    }

    private func assets(_ resources: [String: String]) throws -> GameAssets {
        let entries = resources.map { TestZIP.Entry(path: "data/minecraft/\($0.key).json", text: $0.value) }
        return try #require(GameAssets(data: Data(TestZIP.zip([
            .init(path: "version.json", text: #"{"id":"test","world_version":1}"#)
        ] + entries))))
    }

    @Test func resourceNumbersKeepGameIntegerAndFloatSemanticsAcrossDimensionProjections() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let world = try world(at: root, definitions: [
            "example:numbers": definition(type: .string("numbers"), noise: .string("numbers"))
        ])
        let assets = try assets([
            "dimension_type/numbers": #"{"min_y":4294967232.9,"height":4294967680.9,"logical_height":4294967424.9,"has_ceiling":true,"coordinate_scale":8.5,"has_skylight":true,"monster_spawn_block_light_limit":4294967303.9,"monster_spawn_light_level":{"type":"uniform","min_inclusive":4294967297.9,"max_inclusive":15.9},"attributes":{"visual/sun_angle":1.0000000596046448,"visual/sky_light_color":4296160342.9,"gameplay/sky_light_level":1.0000000596046448}}"#,
            "worldgen/noise_settings/numbers": #"{"noise":{"min_y":-64.9,"height":128.9},"sea_level":9223372036854775871}"#
        ])
        let read = try #require(try world.dimensionSettings(assets: assets)["example:numbers"])
        let type = try #require(read.type), noise = try #require(read.noiseGeneration)
        #expect(type.buildRange == -64...319 && type.logicalHeight == 128 && type.hasCeiling)
        #expect(type.coordinateScale == 8.5 && type.time?.hasSkylight == true)
        #expect(type.monsterSpawnBlockLightLimit == 7 && type.monsterSpawnLightLevel == 1...15)
        #expect(type.baseSkyLighting?.sunAngle.bitPattern == 0x3f80_0001)
        #expect(type.baseSkyLightLevel?.bitPattern == 0x3f80_0001)
        #expect(type.baseSkyLighting?.skyLightColor == SIMD3<Float>(18, 52, 86) / 255)
        #expect(noise.range == -64..<64 && noise.seaLevel == 63)
    }

    @Test func savedGeneratorReferencesAreIndependentOfDimensionNamesAndLogicalHeight() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let world = try world(at: root, definitions: [
            "example:underground": definition(type: .string("the_nether"), noise: .string("nether")),
            "minecraft:the_nether": definition(type: .string("overworld"), noise: .string("floating_islands")),
            "example:inline": definition(type: type(logical: 16), noise: noise()),
        ])
        let files = ["level.dat", "data/minecraft/world_gen_settings.dat"].map { root.appendingPathComponent($0) }
        let before = try files.map { try Data(contentsOf: $0) }
        let assets = try assets([
            "dimension_type/the_nether": #"{"min_y":0,"height":256,"logical_height":128,"has_ceiling":true}"#,
            "dimension_type/overworld": #"{"min_y":-64,"height":384,"logical_height":384,"has_ceiling":false}"#,
            "worldgen/noise_settings/nether": #"{"noise":{"min_y":0,"height":128},"sea_level":32}"#,
            "worldgen/noise_settings/floating_islands": #"{"noise":{"min_y":0,"height":256},"sea_level":-64}"#
        ])
        let settings = try world.dimensionSettings(assets: assets)
        let underground = try #require(settings["example:underground"])
        let dimensionType = try #require(underground.type)
        let generator = try #require(underground.noiseGeneration)
        #expect(dimensionType.buildRange == 0...255 && dimensionType.hasCeiling)
        #expect(generator.range == 0..<128)
        #expect(generator.seaLevel == 32)
        #expect(generator.surfaceRuleRange(in: dimensionType).upperBound - 1 == 127)
        #expect(settings["minecraft:the_nether"]?.type?.hasCeiling == false)
        #expect(settings["minecraft:the_nether"]?.noiseGeneration?.range == 0..<256)
        #expect(settings["minecraft:the_nether"]?.noiseGeneration?.seaLevel == -64)
        let inline = try #require(settings["example:inline"])
        #expect(inline.noiseGeneration?.surfaceRuleRange(in: try #require(inline.type)) == 0..<128)
        #expect(inline.noiseGeneration?.seaLevel == nil)
        #expect(try world.dimensionTypes(assets: assets) == settings.compactMapValues(\.type))
        #expect(try files.map { try Data(contentsOf: $0) } == before)
    }

    @Test func missingGameResourcesDoNotInventNoiseDefaults() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let references = ["overworld", "nether", "custom:unknown"]
        let definitions = references.enumerated().map { index, name in
            ("example:dimension\(index)", definition(type: type(), noise: .string(name)))
        }
        let world = try world(at: root, definitions: Dictionary(uniqueKeysWithValues: definitions))
        let settings = try world.dimensionSettings(assets: nil)
        #expect(settings.count == references.count)
        #expect(settings.values.allSatisfy { $0.noiseGeneration == nil && $0.type?.buildRange == 0...255 })
    }

    @Test func surfaceAnchorsUseGenerationContextRatherThanAHeightIntersection() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let world = try world(at: root, definitions: [
            "example:offset": definition(type: type(minY: -64, height: 128), noise: noise(minY: 0, height: 128)),
            "example:empty": definition(type: type(), noise: noise(minY: 16, height: 0)),
        ])
        let settings = try world.dimensionSettings(assets: nil)
        let offset = try #require(settings["example:offset"])
        #expect(offset.type?.buildRange == -64...63)
        // WorldGenerationContext takes max(minima) and min(heights), not intersected endpoints.
        #expect(offset.noiseGeneration?.surfaceRuleRange(in: try #require(offset.type)) == 0..<128)
        let empty = try #require(settings["example:empty"])
        #expect(empty.noiseGeneration?.range.isEmpty == true)
        #expect(empty.noiseGeneration?.surfaceRuleRange(in: try #require(empty.type)).isEmpty == true)
    }

    @Test func inlineLegacySettingsRemainReadableWithoutKnownVanillaDefaults() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let world = try world(at: root, definitions: [
            "example:inline": definition(type: type(), noise: noise(minY: -2032, height: 4064, seaLevel: .int(47))),
            "example:reference": definition(type: .string("the_nether"), noise: .string("nether")),
        ], version: 9999, modern: false)
        let settings = try world.dimensionSettings(assets: nil)
        #expect(settings["example:inline"]?.noiseGeneration?.range == -2032..<2032)
        #expect(settings["example:inline"]?.noiseGeneration?.seaLevel == 47)
        #expect(settings["example:inline"]?.type?.buildRange == 0...255)
        #expect(settings["example:reference"]?.type == nil)
        #expect(settings["example:reference"]?.noiseGeneration == nil)
    }

    @Test func onlyTheSavedNoiseGeneratorUsesTheseSettingsAndAliasesRemainAmbiguous() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let world = try world(at: root, definitions: [
            "example:short": definition(type: type(), noise: noise(), generator: "noise"),
            "example:empty_namespace": definition(type: type(), noise: noise(), generator: ":noise"),
            "example:foreign": definition(type: type(), noise: noise(), generator: "example:noise"),
            "example:flat": definition(type: type(), noise: noise(), generator: "minecraft:flat"),
            "example:invalid": definition(type: type(), noise: noise(), generator: "Bad ID"),
            "overworld": definition(type: type(), noise: noise()),
            "minecraft:overworld": definition(type: type(), noise: noise()),
            "invalid ID": definition(type: type(), noise: noise()),
        ])
        let settings = try world.dimensionSettings(assets: nil)
        #expect(settings.count == 5)
        #expect(settings["example:short"]?.noiseGeneration?.height == 128)
        #expect(settings["example:empty_namespace"]?.noiseGeneration?.height == 128)
        for id in ["foreign", "flat", "invalid"] {
            #expect(settings["example:" + id]?.noiseGeneration == nil)
            #expect(settings["example:" + id]?.type?.hasCeiling == true)
        }
    }

    @Test func malformedBoundsStayUnavailableWithoutDiscardingTheType() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let invalid: [NBT] = [noise(minY: -2033), noise(minY: 2032, height: 0), noise(minY: 1),
                             noise(height: -16), noise(height: 17), noise(height: 4080),
                             noise(minY: 2016, height: 32), noise(minY: .max), noise(height: .max),
                             .compound([:]), .compound(["noise": .compound(["min_y": .float(0), "height": .int(128)])])]
        let world = try world(at: root, definitions: Dictionary(uniqueKeysWithValues: invalid.enumerated().map {
            ("example:bad\($0.offset)", definition(type: type(), noise: $0.element))
        }))
        let settings = try world.dimensionSettings(assets: nil)
        #expect(settings.count == invalid.count)
        #expect(settings.values.allSatisfy { $0.type != nil && $0.noiseGeneration == nil })
    }

    @Test func noiseResourcesSharePackPriorityAndMalformedOverridesBlockFallback() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        _ = try pack("Lower", at: root, json: "{\"noise\":{\"min_y\":-64,\"height\":192},\"sea_level\":-32}")
        let upper = try pack("Upper", at: root, json: "{\"noise\":{\"min_y\":0,\"height\":64},\"sea_level\":47}")
        let world = try world(at: root, definitions: ["example:mine": definition(type: type(), noise: .string("example:custom"))],
                              packs: ["vanilla", "file/Lower", "file/Upper"])
        #expect(try world.dimensionSettings(assets: nil)["example:mine"]?.noiseGeneration?.range == 0..<64)
        #expect(try world.dimensionSettings(assets: nil)["example:mine"]?.noiseGeneration?.seaLevel == 47)
        try FileManager.default.removeItem(at: upper)
        #expect(try world.dimensionSettings(assets: nil)["example:mine"]?.noiseGeneration?.range == -64..<128)
        #expect(try world.dimensionSettings(assets: nil)["example:mine"]?.noiseGeneration?.seaLevel == -32)
        for (json, range) in [("{\"noise\":{\"min_y\":0.5,\"height\":128}}", 0..<128),
                              ("{\"noise\":{\"min_y\":0,\"height\":1e100}}", 0..<0)] {
            try Fixtures.write(Array(json.utf8), to: upper)
            #expect(try world.dimensionSettings(assets: nil)["example:mine"]?.noiseGeneration?.range == range)
        }
        for bad in ["{}", "{\"noise\":{\"min_y\":1.5,\"height\":128}}", "{\"noise\":{\"min_y\":0,\"height\":17.5}}"] {
            try Fixtures.write(Array(bad.utf8), to: upper)
            let value = try #require(try world.dimensionSettings(assets: nil)["example:mine"])
            #expect(value.type?.height == 256 && value.noiseGeneration == nil)
        }
    }

    @Test func inlineSeaLevelsKeepReadableBoundsAndDoNotClampToTheirRange() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let cases: [(NBT?, Int?)] = [
            (.int(0), 0), (.int(-64), -64), (.int(10_000), 10_000),
            (.int(.min), Int(Int32.min)), (.long(Int64(Int32.max)), Int(Int32.max)),
            (nil, nil), (.string("63"), nil), (.float(63), nil), (.double(63), nil), (.compound([:]), nil),
            (.long(Int64(Int32.min) - 1), nil), (.long(Int64(Int32.max) + 1), nil),
        ]
        let definitions = Dictionary(uniqueKeysWithValues: cases.enumerated().map {
            ("example:case\($0.offset)", definition(type: type(), noise: noise(seaLevel: $0.element.0)))
        })
        let settings = try world(at: root, definitions: definitions).dimensionSettings(assets: nil)
        for (index, entry) in cases.enumerated() {
            let generation = try #require(settings["example:case\(index)"]?.noiseGeneration)
            #expect(generation.range == 0..<128)
            #expect(generation.seaLevel == entry.1)
        }
    }

    @Test func JSONSeaLevelValidationNeverFallsBackToAnotherResource() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        _ = try pack("Lower", at: root, json: "{\"noise\":{\"min_y\":-64,\"height\":192},\"sea_level\":32}")
        let upper = try pack("Upper", at: root)
        let world = try world(at: root, definitions: ["example:mine": definition(type: type(), noise: .string("example:custom"))],
                              packs: ["vanilla", "file/Lower", "file/Upper"])
        let cases: [(String?, Int?)] = [
            ("-64", -64), ("0", 0), ("2147483647", Int(Int32.max)), ("-2147483648", Int(Int32.min)),
            ("63.0", 63), ("6.3e1", 63),
            (nil, nil), ("null", nil), ("true", nil), ("\"63\"", nil), ("1.5", 1), ("-1.5", -1),
            ("2147483648", Int(Int32.min)), ("-2147483649", Int(Int32.max)), ("{}", nil),
            ("1e100", 0), ("18446744073709551679.9", 63),
        ]
        for (raw, expected) in cases {
            let field = raw.map { ",\"sea_level\":\($0)" } ?? ""
            try Fixtures.write(Array("{\"noise\":{\"min_y\":0,\"height\":64}\(field)}".utf8), to: upper)
            let generation = try #require(try world.dimensionSettings(assets: nil)["example:mine"]?.noiseGeneration)
            #expect(generation.range == 0..<64)
            #expect(generation.seaLevel == expected)
        }
    }

    @Test(arguments: ["file/Missing", "file/Archive.zip", "unknown_builtin", "file/../Outside",
                      "file/Overlay", "file/Filtered"])
    func unsupportedHigherPacksLeaveReferencedNoiseUnknown(packID: String) throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        try Fixtures.write([0], to: root.appendingPathComponent("datapacks/Archive.zip"))
        _ = try pack("Overlay", at: root, metadata: "{\"pack\":{},\"overlays\":{\"entries\":[]}}")
        _ = try pack("Filtered", at: root, metadata: "{\"pack\":{},\"filter\":{\"block\":[]}}")
        let world = try world(at: root, definitions: ["example:mine": definition(type: type(), noise: .string("nether")),
                                                      "example:inline": definition(type: type(), noise: noise())],
                              packs: ["vanilla", packID])
        let settings = try world.dimensionSettings(assets: nil)
        #expect(settings["example:mine"]?.type != nil && settings["example:mine"]?.noiseGeneration == nil)
        #expect(settings["example:inline"]?.noiseGeneration?.height == 128)
    }

    @Test func noisePathsStayInThePackAndTypeOnlyReadsDoNotOpenGeneratorFiles() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let file = try pack("Custom", at: root)
        let outside = root.appendingPathComponent("outside.json")
        try FileManager.default.copyItem(at: file, to: outside)
        try FileManager.default.createSymbolicLink(at: file.deletingLastPathComponent().appendingPathComponent("escape.json"),
                                                   withDestinationURL: outside)
        let directory = file.deletingLastPathComponent().appendingPathComponent("directory.json")
        let world = try world(at: root, definitions: [
            "example:escape": definition(type: type(), noise: .string("example:escape")),
            "example:dot": definition(type: type(), noise: .string("example:../outside")),
            "example:read_error": definition(type: type(), noise: .string("example:directory")),
        ], packs: ["file/Custom"])
        #expect(try world.dimensionSettings(assets: nil).values.allSatisfy { $0.noiseGeneration == nil })
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        #expect(try world.dimensionTypes(assets: nil).count == 3)
        #expect(try world.dimensionSettings(assets: nil).values.allSatisfy { $0.noiseGeneration == nil })
        try FileManager.default.removeItem(at: directory)
        try FileManager.default.copyItem(at: file, to: directory)
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: directory.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: directory.path) }
        #expect(try world.dimensionTypes(assets: nil).count == 3)
        #expect(throws: (any Error).self) { try world.dimensionSettings(assets: nil) }
    }

    @Test func savedDimensionRegistriesSkipLinkedOverridesAndKeepMalformedRegularShadowing() throws {
        let root = try Fixtures.tempDirectory(), fm = FileManager.default
        defer { try? fm.removeItem(at: root) }
        _ = try pack("Low", at: root)
        _ = try pack("High", at: root)
        let low = root.appendingPathComponent("datapacks/Low"), high = root.appendingPathComponent("datapacks/High")
        let categories = [
            ("dimension_type", #"{"min_y":0,"height":128,"logical_height":128,"has_ceiling":false}"#,
             #"{"min_y":0,"height":256,"logical_height":256,"has_ceiling":false}"#),
            ("worldgen/noise_settings", #"{"noise":{"min_y":0,"height":128}}"#,
             #"{"noise":{"min_y":0,"height":256}}"#)
        ]
        for (category, lower, higher) in categories {
            let lowCategory = low.appendingPathComponent("data/example/" + category)
            let highCategory = high.appendingPathComponent("data/example/" + category)
            for name in ["linked", "invalid", "alias/entry"] {
                try Fixtures.write(Array(lower.utf8), to: lowCategory.appendingPathComponent(name + ".json"))
            }
            try Fixtures.write(Array(lower.utf8), to: low.appendingPathComponent("data/category_alias/" + category + "/target.json"))
            for name in ["target", "nested/entry"] {
                try Fixtures.write(Array(higher.utf8), to: highCategory.appendingPathComponent(name + ".json"))
            }
            try Fixtures.write(Array("invalid JSON".utf8), to: highCategory.appendingPathComponent("invalid.json"))
            try fm.createSymbolicLink(at: highCategory.appendingPathComponent("linked.json"),
                                      withDestinationURL: highCategory.appendingPathComponent("target.json"))
            try fm.createSymbolicLink(at: highCategory.appendingPathComponent("alias"),
                                      withDestinationURL: highCategory.appendingPathComponent("nested"))
            try fm.createSymbolicLink(at: highCategory.appendingPathComponent("nested/cycle"), withDestinationURL: highCategory)
            let alias = high.appendingPathComponent("data/category_alias/" + category)
            try fm.createDirectory(at: alias.deletingLastPathComponent(), withIntermediateDirectories: true)
            try fm.createSymbolicLink(at: alias, withDestinationURL: highCategory)
        }
        try fm.createSymbolicLink(at: high.appendingPathComponent("data/namespace_alias"),
                                  withDestinationURL: high.appendingPathComponent("data/example"))
        let references = ["test:linked": "example:linked", "test:descendant": "example:alias/entry",
                          "test:category": "category_alias:target", "test:namespace": "namespace_alias:target",
                          "test:invalid": "example:invalid"]
        let world = try world(at: root, definitions: references.mapValues {
            definition(type: .string($0), noise: .string($0))
        }, packs: ["file/Low", "file/High"])
        let settings = try world.dimensionSettings(assets: nil)
        for id in ["test:linked", "test:descendant", "test:category"] {
            #expect(settings[id]?.type?.height == 128)
            #expect(settings[id]?.noiseGeneration?.height == 128)
        }
        #expect(settings["test:namespace"]?.type?.height == 256)
        #expect(settings["test:namespace"]?.noiseGeneration?.height == 256)
        #expect(settings["test:invalid"]?.type == nil && settings["test:invalid"]?.noiseGeneration == nil)
        #expect(try world.dimensionTypes(assets: nil) == settings.compactMapValues(\.type))
    }

    /// A dimension that a data pack adds to a world isn't in the world's saved settings.
    @Test func enabledPacksDefineDimensionsTheSaveDoesNotList() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        func add(_ pack: String, _ files: [String: String]) throws {
            let folder = root.appendingPathComponent("datapacks/" + pack)
            try Fixtures.write(Array(#"{"pack":{"min_format":121,"max_format":121,"description":"Test"}}"#.utf8),
                               to: folder.appendingPathComponent("pack.mcmeta"))
            for (path, text) in files {
                try Fixtures.write(Array(text.utf8), to: folder.appendingPathComponent("data/\(path).json"))
            }
        }
        let bounds = #""logical_height":64,"has_ceiling":false"#
        try add("Map", [
            "map/dimension/lobby": #"{"type":"tall","generator":{"type":"minecraft:flat","settings":{"layers":[]}}}"#,
            "map/dimension/copy": #"{"type":"minecraft:tall","generator":{"type":"noise","settings":"minecraft:hills"}}"#,
            "map/dimension/inline": #"{"type":{"min_y":0,"height":64,\#(bounds)},"generator":{"type":"minecraft:noise","settings":{"noise":{"min_y":0,"height":32}}}}"#,
            "map/dimension/broken": "{", "map/dimension/typeless": "{}",
            "example/dimension/both": #"{"type":"minecraft:tall"}"#,
        ])
        try add("Low", ["example/dimension/both": #"{"type":"map:unused"}"#])
        try add("Off", ["map/dimension/disabled": #"{"type":"minecraft:tall"}"#])
        let assets = try assets([
            "dimension_type/tall": #"{"min_y":-64,"height":384,\#(bounds)}"#,
            "worldgen/noise_settings/hills": #"{"noise":{"min_y":-64,"height":128}}"#,
        ])
        let saved = ["example:saved": definition(type: type(), noise: noise()),
                     "example:both": definition(type: type(), noise: noise()),
                     "map:broken": definition(type: type(), noise: noise())]
        let world = try world(at: root, definitions: saved, packs: ["vanilla", "file/Low", "file/Map"])
        let settings = try world.dimensionSettings(assets: assets)
        #expect(Set(settings.keys) == ["example:saved", "example:both", "map:lobby", "map:copy", "map:inline", "map:typeless"])
        #expect(settings["map:lobby"]?.type?.buildRange == -64...319 && settings["map:lobby"]?.noiseGeneration == nil)
        #expect(settings["map:copy"]?.type?.buildRange == -64...319 && settings["map:copy"]?.noiseGeneration?.range == -64..<64)
        #expect(settings["map:inline"]?.type?.height == 64 && settings["map:inline"]?.noiseGeneration?.range == 0..<32)
        #expect(settings["map:typeless"]?.type == nil)
        // A pack's definition replaces the saved one, whole.
        #expect(settings["example:both"]?.type?.height == 384 && settings["example:both"]?.noiseGeneration == nil)
        #expect(settings["example:saved"]?.type?.height == 256)
        #expect(try world.dimensionTypes(assets: assets) == settings.compactMapValues(\.type))
        // Without a game, a pack's own values stay readable and its references don't.
        let alone = try world.dimensionSettings(assets: nil)
        #expect(alone["map:inline"]?.type?.height == 64 && alone["example:saved"]?.type?.height == 256)
        #expect(alone["map:lobby"] != nil && alone["map:lobby"]?.type == nil)
    }

    /// A world may have no saved settings, or a modern record without dimensions. The settings in level.dat are out of date beside that record.
    @Test(arguments: [false, true]) func enabledPacksDefineDimensionsWithoutASavedList(hasModernRecord: Bool) throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        _ = try pack("Map", at: root)
        try Fixtures.write(Array(#"{"type":{"min_y":0,"height":64,"logical_height":64,"has_ceiling":false},"generator":{"type":"minecraft:noise","settings":{"noise":{"min_y":0,"height":32}}}}"#.utf8),
                           to: root.appendingPathComponent("datapacks/Map/data/map/dimension/inline.json"))
        var data: [String: NBT] = ["LevelName": .string("No List"), "DataVersion": .int(5023),
                                  "DataPacks": .compound(["Enabled": .list(.string, [.string("vanilla"), .string("file/Map")])])]
        if hasModernRecord {
            data["WorldGenSettings"] = .compound(["dimensions": .compound(["example:stale": definition(type: type(), noise: noise())])])
            try Fixtures.writeGzippedNBT(.compound(["DataVersion": .int(5023), "data": .compound([:])]),
                                        to: root.appendingPathComponent("data/minecraft/world_gen_settings.dat"))
        }
        try Fixtures.writeGzippedNBT(.compound(["Data": .compound(data)]), to: root.appendingPathComponent("level.dat"))
        let world = try World(contentsOf: root)
        let settings = try world.dimensionSettings(assets: nil)
        #expect(Array(settings.keys) == ["map:inline"])
        #expect(settings["map:inline"]?.type?.height == 64 && settings["map:inline"]?.noiseGeneration?.range == 0..<32)
        #expect(try world.dimensionTypes(assets: nil) == settings.compactMapValues(\.type))
    }

    @Test func savedDimensionsStayReadableBelowAPackThatCannotBeRead() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let world = try world(at: root, definitions: ["example:mine": definition(type: type(), noise: noise())],
                              packs: ["vanilla", "file/Missing"])
        #expect(try world.dimensionSettings(assets: nil)["example:mine"]?.type?.height == 256)
    }

    @Test func anExistingModernRecordDoesNotResurrectLegacyGenerationSettings() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let world = try world(at: root, definitions: ["example:mine": definition(type: type(), noise: noise())], modern: false)
        try Fixtures.writeGzippedNBT(.compound(["DataVersion": .int(5023), "data": .compound([:])]),
                                    to: root.appendingPathComponent("data/minecraft/world_gen_settings.dat"))
        #expect(try world.dimensionSettings(assets: nil).isEmpty)
    }
}
