import ChunkseeKitTestSupport
import CryptoKit
import Foundation
import Testing
@testable import ChunkseeKit

/// These fixture outputs are the persisted reader contract, not a second implementation.
/// A changed output requires a new reviewed contract and baseline; retain earlier entries.
/// Unexercised behavior still needs review of the owning interpretation version.
@Suite struct InterpretationOutputTests {
    // Freeze the complete published contract rather than looking up today's generated constants.
    // A generated/dependent identity change needs a new baseline, not a copied reader counter.
    private let terrain1 = InterpretationVersion(domain: "terrain", revision: 1,
        generatedFacts: "ecf3d4cb262728a6dc1418c48cb262fa32d4415dcdb64287ea520c87ba1b8702", dependencies: [])
    private let terrain2 = InterpretationVersion(domain: "terrain", revision: 2,
        generatedFacts: "ecf3d4cb262728a6dc1418c48cb262fa32d4415dcdb64287ea520c87ba1b8702", dependencies: [])
    private let terrain3 = InterpretationVersion(domain: "terrain", revision: 3,
        generatedFacts: "ecf3d4cb262728a6dc1418c48cb262fa32d4415dcdb64287ea520c87ba1b8702", dependencies: [])
    // Minecraft 26.4 (#217): regenerated facts and the game's textual namespace rule in save upgrades.
    private let terrain4 = InterpretationVersion(domain: "terrain", revision: 4,
        generatedFacts: "bf59cfb13ab554267afaad8c5a58fc79e18cb599c52460e71bcfb50c7687eb62", dependencies: [])
    private let terrain5 = InterpretationVersion(domain: "terrain", revision: 5,
        generatedFacts: "85f78aa8d35baa1b1dd6d6bffd3842a1dd1e775015be541114fb51763860482d", dependencies: [])
    private let terrain5b = InterpretationVersion(domain: "terrain", revision: 5,
        generatedFacts: "bc2f5959b7f482b516b8f2077cc3c21b4956b8e67d65c427962eae9b79e8a40b", dependencies: [])
    private let assets1 = InterpretationVersion(domain: "assets", revision: 1,
        generatedFacts: "ef1322bcbb857bc0cbf1cba79338b436fa18acb2bc11c88f95287a16fb361d7c", dependencies: [])
    private let assets2 = InterpretationVersion(domain: "assets", revision: 2,
        generatedFacts: "ef1322bcbb857bc0cbf1cba79338b436fa18acb2bc11c88f95287a16fb361d7c", dependencies: [])
    private let assets2VillagerDefaults = InterpretationVersion(domain: "assets", revision: 2,
        generatedFacts: "f3de48d22ee2c5331d70aa3384aa9bf309dec48627777ce616dd20f043adf115", dependencies: [])
    // Minecraft 26.4 (#217): regenerated facts and Gson 2.15's number rule in the shared JSON reader.
    private let assets3 = InterpretationVersion(domain: "assets", revision: 3,
        generatedFacts: "43b0cefd156524c8628bb36b5f4233db6f1af5b96ba587c473b010f234c4a6f0", dependencies: [])
    private let assets3b = InterpretationVersion(domain: "assets", revision: 3,
        generatedFacts: "35b757cd7d24b5e782fdd0498af2962c1c7a7bcf41ef52fbf43c2be94aa0a9b1", dependencies: [])
    private let assets3c = InterpretationVersion(domain: "assets", revision: 3,
        generatedFacts: "90026e96dc20be5ca4fc5a6cc4668698f3152fa74f7985e0bf750bec216fa839", dependencies: [])
    private let assets3d = InterpretationVersion(domain: "assets", revision: 3,
        generatedFacts: "a71eef98bbbe1aad448e8238347cd21be626a964e0db65fb0bd8f1612e91deba", dependencies: [])
    private let assets3e = InterpretationVersion(domain: "assets", revision: 3,
        generatedFacts: "9ffaed4627791b980b7b22f4ef57cdd2e3b7f019786d4113f5b495253f05ad02", dependencies: [])
    private var light1: InterpretationVersion {
        .init(domain: "light", revision: 1,
            generatedFacts: "e665beb8560af59ac4835d84dcd2a21b455e44c097d2e82853c5fb88bc626ccc", dependencies: [terrain1])
    }
    private var light1Terrain2: InterpretationVersion {
        .init(domain: "light", revision: 1,
            generatedFacts: "e665beb8560af59ac4835d84dcd2a21b455e44c097d2e82853c5fb88bc626ccc", dependencies: [terrain2])
    }
    private var light1Terrain3: InterpretationVersion {
        .init(domain: "light", revision: 1,
            generatedFacts: "e665beb8560af59ac4835d84dcd2a21b455e44c097d2e82853c5fb88bc626ccc", dependencies: [terrain3])
    }
    private var light1Terrain4: InterpretationVersion {
        .init(domain: "light", revision: 1,
            generatedFacts: "e665beb8560af59ac4835d84dcd2a21b455e44c097d2e82853c5fb88bc626ccc", dependencies: [terrain4])
    }
    private var light1Terrain5: InterpretationVersion {
        .init(domain: "light", revision: 1,
            generatedFacts: "c7882ae33f5d7d389ee6f81807f5a7f0ae6a2f24327b8ac38d7713dd461a2984", dependencies: [terrain5])
    }
    private var light1Terrain5b: InterpretationVersion {
        .init(domain: "light", revision: 1,
            generatedFacts: "3d6b6efa0b088dd17d80b87d10f6797b3f54c54da9d474e6507efb0e0b8d66f5", dependencies: [terrain5b])
    }
    private var regionFacts29: InterpretationVersion {
        .init(domain: "regionFacts", revision: 29,
            generatedFacts: "1f879b3155b000dd66139087f8ee3d12bcff5d3dd6f649e13508aab0676064c7", dependencies: [terrain1])
    }
    private var regionFacts30: InterpretationVersion {
        .init(domain: "regionFacts", revision: 30,
            generatedFacts: "1f879b3155b000dd66139087f8ee3d12bcff5d3dd6f649e13508aab0676064c7", dependencies: [terrain2])
    }
    private var regionFacts31: InterpretationVersion {
        .init(domain: "regionFacts", revision: 31,
            generatedFacts: "1f879b3155b000dd66139087f8ee3d12bcff5d3dd6f649e13508aab0676064c7", dependencies: [terrain2])
    }
    private var regionFacts32: InterpretationVersion {
        .init(domain: "regionFacts", revision: 32,
            generatedFacts: "1f879b3155b000dd66139087f8ee3d12bcff5d3dd6f649e13508aab0676064c7", dependencies: [terrain2])
    }
    private var regionFacts33: InterpretationVersion {
        .init(domain: "regionFacts", revision: 33,
            generatedFacts: "6afb63a4e924041cd0ea6d94cd632680b32fa2cae558224f66fe6d62ac54b287", dependencies: [terrain2])
    }
    private var regionFacts34: InterpretationVersion {
        .init(domain: "regionFacts", revision: 34,
            generatedFacts: "5c5168ccdb0d4407fc19f2e7decc7178dd453dd4a3327b4136e9bf2a44c99574", dependencies: [terrain2])
    }
    private var regionFacts35: InterpretationVersion {
        .init(domain: "regionFacts", revision: 35,
            generatedFacts: "5c5168ccdb0d4407fc19f2e7decc7178dd453dd4a3327b4136e9bf2a44c99574", dependencies: [terrain2])
    }

    private var regionFacts36: InterpretationVersion {
        .init(domain: "regionFacts", revision: 36,
            generatedFacts: "5c5168ccdb0d4407fc19f2e7decc7178dd453dd4a3327b4136e9bf2a44c99574", dependencies: [terrain2])
    }
    private var regionFacts36Terrain3: InterpretationVersion {
        .init(domain: "regionFacts", revision: 36,
            generatedFacts: "5c5168ccdb0d4407fc19f2e7decc7178dd453dd4a3327b4136e9bf2a44c99574", dependencies: [terrain3])
    }
    private var regionFacts36Terrain4: InterpretationVersion {
        .init(domain: "regionFacts", revision: 36,
            generatedFacts: "412ce1fc4aa40d28c2918dd6a89949f11fb9903fad7e28d318d6543a2da6484e", dependencies: [terrain4])
    }
    private var regionFacts36Terrain5: InterpretationVersion {
        .init(domain: "regionFacts", revision: 36,
            generatedFacts: "dd3c6821ea335e14f2b28ecc0ed030ca1c46f2972f47a9022337b65426680aa7", dependencies: [terrain5])
    }
    private var regionFacts37: InterpretationVersion {
        .init(domain: "regionFacts", revision: 37,
            generatedFacts: "412ce1fc4aa40d28c2918dd6a89949f11fb9903fad7e28d318d6543a2da6484e", dependencies: [terrain4])
    }
    private var regionFacts37Terrain5: InterpretationVersion {
        .init(domain: "regionFacts", revision: 37,
            generatedFacts: "dd3c6821ea335e14f2b28ecc0ed030ca1c46f2972f47a9022337b65426680aa7", dependencies: [terrain5])
    }
    private var regionFacts39Terrain5: InterpretationVersion {
        .init(domain: "regionFacts", revision: 39,
            generatedFacts: "dd3c6821ea335e14f2b28ecc0ed030ca1c46f2972f47a9022337b65426680aa7", dependencies: [terrain5])
    }
    private var regionFacts38: InterpretationVersion {
        .init(domain: "regionFacts", revision: 38,
            generatedFacts: "412ce1fc4aa40d28c2918dd6a89949f11fb9903fad7e28d318d6543a2da6484e", dependencies: [terrain4])
    }
    private var regionFacts38Terrain5: InterpretationVersion {
        .init(domain: "regionFacts", revision: 38,
            generatedFacts: "dd3c6821ea335e14f2b28ecc0ed030ca1c46f2972f47a9022337b65426680aa7", dependencies: [terrain5])
    }
    private var regionFacts40Terrain5: InterpretationVersion {
        .init(domain: "regionFacts", revision: 40,
            generatedFacts: "dd3c6821ea335e14f2b28ecc0ed030ca1c46f2972f47a9022337b65426680aa7", dependencies: [terrain5])
    }
    private var regionFacts40Terrain5b: InterpretationVersion {
        .init(domain: "regionFacts", revision: 40,
            generatedFacts: "0b2db5954a90d6542fe5cdfb51b0b1cd22e6b6f9b27a206e0f123eb715f6e9d7", dependencies: [terrain5b])
    }

    private func check(_ output: some Encodable, version: InterpretationVersion,
                       baselines: [InterpretationVersion: String],
                       propertyListBaselines: [InterpretationVersion: String]) throws {
        let actual = try InterpretationKey.identity(of: output)
        #expect(propertyListBaselines[version] == actual,
                "\(version.domain) revision \(version.revision), plist output SHA-256: \(actual)")
        // Keep the former JSON witnesses in tests only. Unchanged reader contracts must
        // still reproduce them, independently of the new cache-key serialization.
        if let previous = baselines[version] {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
            encoder.nonConformingFloatEncodingStrategy = .convertToString(
                positiveInfinity: "Infinity", negativeInfinity: "-Infinity", nan: "NaN")
            let legacy = SHA256.hash(data: try encoder.encode(output)).map { String(format: "%02x", $0) }.joined()
            #expect(previous == legacy, "\(version.domain) changed its previously witnessed decoded output")
        }
    }

    private struct TerrainOutput: Encodable {
        let x: Int, z: Int, minSectionY: Int
        let status: String?
        let fullyGenerated: Bool
        let sectionY: [Int]
        let blocks: [[String?]]
        let biomes: [[String?]]
        // Witnessed from terrain revision 3, when one-name palettes began following the chunk's format.
        let perBlockBiomes: [Bool]
        let surface: [Int?]
        let heightmaps: [String: [Int]?]

        init(_ chunk: Chunk) {
            x = chunk.x; z = chunk.z; minSectionY = chunk.minSectionY
            status = chunk.status; fullyGenerated = chunk.isFullyGenerated
            sectionY = chunk.sections.map(\.y)
            blocks = chunk.sections.map { section in
                (0..<4096).map { section.blockStates?[$0]?.description }
            }
            biomes = chunk.sections.map { section in (0..<64).map { section.biomes?[$0] } }
            perBlockBiomes = chunk.sections.map(\.hasPerBlockBiomes)
            surface = chunk.surfaceHeights()
            heightmaps = Dictionary(uniqueKeysWithValues: chunk.heightmapNames.map { ($0, chunk.heightmap($0)) })
        }
    }

    @Test func terrainOutputMatchesItsRevision() throws {
        var blocks = [Int](repeating: 0, count: 4096)
        for column in 0..<256 { blocks[(column % 16) * 256 + column] = 1 + column % 2 }
        let negative = Fixtures.chunk(x: 2, z: -3, dataVersion: 5023, sections: [
            Fixtures.section(y: -1, palette: [.compound(["Name": .string("minecraft:air")]),
                .compound(["Name": .string("minecraft:water")]),
                .compound(["Name": .string("minecraft:oak_log"), "Properties": .compound(["axis": .string("x")])])],
                indices: blocks, biomes: ["minecraft:plains", "minecraft:desert"],
                biomeIndices: (0..<64).map { $0 % 2 }),
        ])
        let legacy = NBT.compound(["DataVersion": .int(2730), "Level": .compound([
            "xPos": .int(0), "zPos": .int(0), "Status": .string("full"),
            "Sections": .list([.compound(["Y": .byte(0),
                "Palette": .list([.compound(["Name": .string("minecraft:grass_path")])]),
                "BlockStates": .longArray([])])]),
            "Biomes": .intArray([Int32](repeating: 1, count: 1024)),
        ])])
        // The same one-name palette in each saved format (#217).
        let oneName = [Fixtures.section(y: 0, palette: [.compound(["Name": .string("minecraft:air")])],
                                        biomes: ["minecraft:plains"])]
        let cellFormat = Fixtures.chunk(x: 3, z: 0, dataVersion: 5023, statusKey: "Status", sections: oneName)
        let perBlockFormat = Fixtures.chunk(x: 4, z: 0, statusKey: "status", sections: oneName)
        let inputs = [RegionFactsTests().terrain(), negative, legacy, cellFormat, perBlockFormat]
        let chunks = try inputs.map { try Chunk(nbt: NBT.read($0.serialized()).value) }
        try check(chunks.map(TerrainOutput.init), version: Chunk.interpretationVersion,
                  baselines: [terrain1: "ae9a3a62f0596f582fbb599d79c3e54c67561c96aba3cd644fa803883c5aeeff",
                              terrain2: "ae9a3a62f0596f582fbb599d79c3e54c67561c96aba3cd644fa803883c5aeeff"],
                  propertyListBaselines: [terrain2: "5f1c251c8e6ee29525e6d44ecabd120f74dc8049fc94e25e42465c1a7e854c1b",
                                          terrain3: "58164e362aa054b9379873d5dadee8bb3468d2f8ef318c6d5d83dec93d8c8219",
                                          terrain4: "58164e362aa054b9379873d5dadee8bb3468d2f8ef318c6d5d83dec93d8c8219",
                                          terrain5: "58164e362aa054b9379873d5dadee8bb3468d2f8ef318c6d5d83dec93d8c8219",
                                          terrain5b: "58164e362aa054b9379873d5dadee8bb3468d2f8ef318c6d5d83dec93d8c8219"])
    }

    private struct LightOutput: Encodable {
        let block: [Int?], resolvedBlock: [Int?], sky: [Int?]
        let checks: [[Bool?]]
    }

    private func lightRules() throws -> [MonsterSpawnLight] {
        try [false, true].map { skylight in
            let type = try #require(DimensionType(.compound([
                "min_y": .int(-64), "height": .int(384), "logical_height": .int(384),
                "has_ceiling": .byte(0), "has_skylight": .byte(skylight ? 1 : 0),
                "monster_spawn_block_light_limit": .int(7), "monster_spawn_light_level": .int(7),
            ])))
            return try #require(MonsterSpawnLight(type: type, skyLightLevel: 11))
        }
    }

    @Test func lightOutputMatchesItsRevision() throws {
        let rules = try lightRules()
        let points = [-17, -16, -1, 0, 15, 16, 32].flatMap { y in
            (0..<16).map { (x: $0, y: y, z: $0 % 2) }
        }
        let outputs = try [false, true].map { valid in
            let section = NBT.compound(["Y": .byte(-1),
                "BlockLight": .byteArray((0..<2048).map { Int8(truncatingIfNeeded: $0) }),
                "SkyLight": .byteArray((0..<2048).map { Int8(truncatingIfNeeded: 255 - $0) })])
            let input = Fixtures.chunk(x: 2, z: -3, dataVersion: 5023,
                sections: [section, .compound(["Y": .byte(0)])], extra: ["isLightOn": .byte(valid ? 1 : 0)])
            let chunk = try Chunk(nbt: NBT.read(input.serialized()).value)
            return LightOutput(
                block: points.map { chunk.blockLight(x: $0.x, y: $0.y, z: $0.z) },
                resolvedBlock: points.map { chunk.resolvedBlockLight(x: $0.x, y: $0.y, z: $0.z) },
                sky: points.map { chunk.skyLight(x: $0.x, y: $0.y, z: $0.z) },
                checks: rules.map { rule in points.map { rule.canPass(in: chunk, x: $0.x, y: $0.y, z: $0.z) } })
        }
        try check(outputs, version: MonsterSpawnLight.interpretationVersion,
                  baselines: [light1: "e2031b194a46173a4fdbb2fe315f70816af820d8081a54cf537b8726bb7ecefb",
                              light1Terrain2: "e2031b194a46173a4fdbb2fe315f70816af820d8081a54cf537b8726bb7ecefb",
                              light1Terrain3: "e2031b194a46173a4fdbb2fe315f70816af820d8081a54cf537b8726bb7ecefb",
                              light1Terrain4: "e2031b194a46173a4fdbb2fe315f70816af820d8081a54cf537b8726bb7ecefb",
                              light1Terrain5: "e2031b194a46173a4fdbb2fe315f70816af820d8081a54cf537b8726bb7ecefb",
                              light1Terrain5b: "e2031b194a46173a4fdbb2fe315f70816af820d8081a54cf537b8726bb7ecefb"],
                  propertyListBaselines: [light1Terrain2: "9b56aedf1ad4e3a8e754c414ab2903ae3c99252ac9bf8daa7bb5d4d3779089da",
                                          light1Terrain3: "9b56aedf1ad4e3a8e754c414ab2903ae3c99252ac9bf8daa7bb5d4d3779089da",
                                          light1Terrain4: "9b56aedf1ad4e3a8e754c414ab2903ae3c99252ac9bf8daa7bb5d4d3779089da",
                                          light1Terrain5: "9b56aedf1ad4e3a8e754c414ab2903ae3c99252ac9bf8daa7bb5d4d3779089da",
                                          light1Terrain5b: "9b56aedf1ad4e3a8e754c414ab2903ae3c99252ac9bf8daa7bb5d4d3779089da"])
    }

    @Test func regionArchiveOutputMatchesItsRevision() throws {
        let fixture = RegionFactsTests()
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let dimension = Dimension(id: "minecraft:overworld", url: root)
        try fixture.write(fixture.terrain(), in: .terrain, dimension: dimension)
        try fixture.write(fixture.entityChunk, in: .entities, dimension: dimension)
        try fixture.write(fixture.poiChunk, in: .pointsOfInterest, dimension: dimension)
        let facts = try dimension.scan(region: fixture.region)
        let reopened = try PropertyListDecoder().decode(RegionFacts.self, from: PropertyListEncoder().encode(facts))
        #expect(try InterpretationKey.identity(of: reopened) == InterpretationKey.identity(of: facts))
        try check(facts, version: RegionFacts.interpretationVersion,
                  baselines: [regionFacts29: "c0e7507380146274ce8e2148ed89e1c5bf65dd0d7f3a0559690c482ee5019ec3",
                              regionFacts30: "6653e5f8c3ae0d15d8cd7e85a909ea3b1c4d1bf048b68439fd37e5f7c2869957",
                              regionFacts31: "d5df7b6ccf913fa15ff32ad7078d5208c37f54fe0fc5d498354c9df686deb234",
                              regionFacts32: "7cbd924ddac97848c95b700aac28a5771da4e0997ae116e867831cd0de51fa5b",
                              // The archive embeds its complete interpretation identity.
                              regionFacts33: "0be1ca5326dd5ab8fb62e6e91aadc9ce562705873bd00483eb7ed1ecd3ae6520",
                              regionFacts34: "1771b2cce9e3308c4e5a00ced2b402e0a7e4efba6d230cc3491597fc7ea805f2",
                              regionFacts35: "332a6537d38f40549930defbdebae1dbc2dcf14fed89e2de4742877550d125b7"],
                  propertyListBaselines: [regionFacts36: "40c5dcec19ed56c5aca85545a189e37ca5a36cbb1430a9849c93d7b1752f328d",
                                          regionFacts36Terrain3: "cd9e152597dbb0c00b3e0967386f794dc61d4f19aeb290ee774042ad8b4e2caf",
                                          regionFacts36Terrain4: "802f793faaf28c884d0b0e5d358ff772e6d7975d8f4dcd19494b71e88e1f05b6",
                                          regionFacts36Terrain5: "521bc978995528977af48440d2b44fb875558581a3a351cdd6be5e85abbefa46",
                                          regionFacts37: "b712f71c4c03d9cb42dfdee4cbef7f21203c087a955235435afbb30770885e2f",
                                          regionFacts37Terrain5: "67017e9399b31556052908550c278fec411f6f571617e52979df9597780585a8",
                                          regionFacts39Terrain5: "f6d0923dfc73c7c61cb1eb21064252cafea8add251687706dc7dd861b76652dc",
                                          regionFacts38: "80b53ade3d0eea968d0959b18555bd3d838badee594bebe6b0ea25ab0895ec24",
                                          regionFacts38Terrain5: "17a245c783cb976810a8155919a67ec594bf022d0a68cc5943b35f9ebb3b8bf1",
                                          regionFacts40Terrain5: "a4c6864b657439cc6117024d75eb8788d366feacac7ac7f8111dbaf493f1d9c8",
                                          regionFacts40Terrain5b: "c979750558adb28512980d2cc18183176c58113ba37d064184a677e62bb227aa"])
    }

    private struct NumericCase {
        let id: String
        let input: NBT
        /// Query the captured game section, so a changed section reader cannot move the probe too.
        let probeY: Int
    }

    /// These inputs extend the ordinary fixtures above without replacing their old baselines.
    /// The numeric oracle is SavedNumericSample; missing fields and layout precedence reuse #316.
    private func numericCases() throws -> [NumericCase] {
        let fixtures = ChunkPrimitiveFieldTests()
        var cases = try SavedNumericSample.all.map { sample in
            NumericCase(id: "numeric/" + sample.id, input: try fixtures.saved(sample), probeY: sample.byteValue * 16)
        }
        let one = try #require(SavedNumericSample.all.first { $0.id == "byte:1" })
        for field in ["xPos", "zPos", "Y", "LastUpdate", "InhabitedTime", "isLightOn"] {
            for (index, invalid) in fixtures.absentOrNonnumeric.enumerated() {
                var input = try #require(fixtures.saved(one).compound)
                if field == "Y" {
                    var section = try #require(input["sections"]?.list?.first?.compound)
                    section["Y"] = invalid
                    input["sections"] = .list([.compound(section)])
                } else { input[field] = invalid }
                cases.append(.init(id: "invalid/\(field)/\(index)", input: .compound(input), probeY: 16))
            }
        }
        let rootTimes = fixtures.absentOrNonnumeric + [.double(-0.5), .float(-0.5), .long(0)]
        for (index, time) in rootTimes.enumerated() {
            var input: [String: NBT] = [
                "xPos": .int(0), "zPos": .int(0), "sections": .list([.compound(["Y": .string("bad")])]),
                "Level": .compound(["InhabitedTime": .double(-1.5)]),
            ]
            input["InhabitedTime"] = time
            cases.append(.init(id: "fallback/\(index)", input: .compound(input), probeY: 0))
        }
        var section = try #require(Fixtures.section(y: 0, palette: [.string("minecraft:stone")]).compound)
        section["Y"] = .short(260)
        let wrapped = NBT.compound(["DataVersion": .int(Int32.max), "InhabitedTime": .double(-0.5), "Level": .compound([
            "xPos": .double(-0.5), "zPos": .long(4_294_967_297), "Status": .string("full"),
            "Sections": .list([.compound(section)]), "InhabitedTime": .float(-0.5), "LastUpdate": .double(-1.5),
            "isLightOn": .int(256),
        ])])
        cases.append(.init(id: "wrapped", input: wrapped, probeY: 64))
        for sample in SavedNumericSample.all {
            let legacy = NBT.compound(["DataVersion": .int(1343), "Level": .compound([
                "xPos": .int(0), "zPos": .int(0), "Status": .string("full"),
                "Sections": .list([.compound(["Y": .byte(0), "Blocks": .byteArray([Int8](repeating: 1, count: 4096))])]),
                "InhabitedTime": sample.tag,
            ])])
            cases.append(.init(id: "legacy/" + sample.id, input: legacy, probeY: 0))
        }
        return cases
    }

    private func numericText<Value: CustomStringConvertible>(_ value: Value?) -> String? {
        value?.description
    }

    @Test func numericTerrainOutputMatchesItsRevision() throws {
        var rows: [[String?]] = []
        for sample in try numericCases() {
            let bytes = sample.input.serialized(), input = try NBT.read(bytes).value
            let chunk = try? Chunk(nbt: input)
            // Include rejection and independent records: a terrain failure must not hide saved time.
            // The fixture's saved floor clips surface queries, even when direct block access succeeds.
            rows.append([
                sample.id, chunk == nil ? "unreadable" : "readable",
                numericText(chunk?.x), numericText(chunk?.z),
                chunk.map { $0.sections.map { String($0.y) }.joined(separator: ",") },
                numericText(chunk?.minSectionY), chunk?.status,
                numericText(chunk?.lastUpdate), numericText(chunk?.inhabitedTime), numericText(chunk?.isLightOn),
                numericText(chunk?.surfaceY(x: 0, z: 0)),
                chunk?.block(x: 0, y: sample.probeY, z: 0)?.description,
                chunk?.biomeSnapshot.biome(x: 0, y: sample.probeY, z: 0),
                numericText(Chunk.inhabitedTime(in: input)),
            ])
            #expect(input.serialized() == bytes)
        }
        #expect(rows.count == 434)
        try check(rows, version: Chunk.interpretationVersion,
                  baselines: [terrain2: "d04dd6272c3deabe0292f97923df3b080ede05e742fd85ec3ee651b9f82ca409",
                              terrain3: "d04dd6272c3deabe0292f97923df3b080ede05e742fd85ec3ee651b9f82ca409",
                              terrain4: "d04dd6272c3deabe0292f97923df3b080ede05e742fd85ec3ee651b9f82ca409",
                              terrain5: "d04dd6272c3deabe0292f97923df3b080ede05e742fd85ec3ee651b9f82ca409",
                              terrain5b: "d04dd6272c3deabe0292f97923df3b080ede05e742fd85ec3ee651b9f82ca409"],
                  propertyListBaselines: [terrain2: "8042173d4715db2f3d6dd5ce1fc2b3ae3f6dadd6615ec6002ae0e22edbb3789c",
                                          terrain3: "8042173d4715db2f3d6dd5ce1fc2b3ae3f6dadd6615ec6002ae0e22edbb3789c",
                                          terrain4: "8042173d4715db2f3d6dd5ce1fc2b3ae3f6dadd6615ec6002ae0e22edbb3789c",
                                          terrain5: "8042173d4715db2f3d6dd5ce1fc2b3ae3f6dadd6615ec6002ae0e22edbb3789c",
                                          terrain5b: "8042173d4715db2f3d6dd5ce1fc2b3ae3f6dadd6615ec6002ae0e22edbb3789c"])
    }

    @Test func numericLightOutputMatchesItsRevision() throws {
        let rules = try lightRules()
        let profiles: [(String, Set<String>)] = [
            ("full", []), ("terrainAndLight", Chunk.keysNotNeededForTerrainAndLight),
            ("terrain", Chunk.keysNotNeededForTerrain), ("biomes", Chunk.keysNotNeededForBiomes),
        ]
        var rows: [[String?]] = []
        for sample in try numericCases() {
            let bytes = sample.input.serialized()
            for (profile, skipping) in profiles {
                let chunk = try? Chunk(nbt: NBT.read(bytes, skipping: skipping).value)
                rows.append([
                    sample.id, profile, numericText(chunk?.isLightOn),
                    numericText(chunk?.blockLight(x: 0, y: sample.probeY, z: 0)),
                    numericText(chunk?.resolvedBlockLight(x: 0, y: sample.probeY, z: 0)),
                    numericText(chunk?.skyLight(x: 0, y: sample.probeY, z: 0)),
                    numericText(chunk.flatMap { rules[0].canPass(in: $0, x: 0, y: sample.probeY, z: 0) }),
                    numericText(chunk.flatMap { rules[1].canPass(in: $0, x: 0, y: sample.probeY, z: 0) }),
                ])
            }
        }
        #expect(rows.count == 1736)
        try check(rows, version: MonsterSpawnLight.interpretationVersion,
                  baselines: [light1Terrain2: "19c9400af6529cb7162d22380b42b519fd3a80c0cef456e24be2334adbe2c5a8",
                              light1Terrain3: "19c9400af6529cb7162d22380b42b519fd3a80c0cef456e24be2334adbe2c5a8",
                              light1Terrain4: "19c9400af6529cb7162d22380b42b519fd3a80c0cef456e24be2334adbe2c5a8",
                              light1Terrain5: "19c9400af6529cb7162d22380b42b519fd3a80c0cef456e24be2334adbe2c5a8",
                              light1Terrain5b: "19c9400af6529cb7162d22380b42b519fd3a80c0cef456e24be2334adbe2c5a8"],
                  propertyListBaselines: [light1Terrain2: "ae53ead3c78b421bf59307922311d3f249d57c48038e75b16f0efa963593c5f7",
                                          light1Terrain3: "ae53ead3c78b421bf59307922311d3f249d57c48038e75b16f0efa963593c5f7",
                                          light1Terrain4: "ae53ead3c78b421bf59307922311d3f249d57c48038e75b16f0efa963593c5f7",
                                          light1Terrain5: "ae53ead3c78b421bf59307922311d3f249d57c48038e75b16f0efa963593c5f7",
                                          light1Terrain5b: "ae53ead3c78b421bf59307922311d3f249d57c48038e75b16f0efa963593c5f7"])
    }

    @Test func numericRegionArchiveOutputMatchesItsRevision() throws {
        let cases = try numericCases()
        try #require(cases.count <= 1024)
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let dimension = Dimension(id: "minecraft:overworld", url: root), position = RegionPosition(x: 0, z: 0)
        let bytes = try Fixtures.region(cases.enumerated().map { index, sample in
            .init(localX: index % 32, localZ: index / 32, nbt: sample.input)
        })
        let url = dimension.regionURL(.terrain, at: position)
        try Fixtures.write(bytes, to: url)
        let scanned = try dimension.scan(region: position)
        let facts = try PropertyListDecoder().decode(RegionFacts.self, from: PropertyListEncoder().encode(scanned))
        #expect(try InterpretationKey.identity(of: facts) == InterpretationKey.identity(of: scanned))
        #expect(facts.inhabitedTimes == (try dimension.inhabitedTimes(regionX: 0, regionZ: 0)))
        #expect(try Data(contentsOf: url) == Data(bytes))
        let chunks = Dictionary(uniqueKeysWithValues: facts.chunks.map { ($0.position, $0) })
        var rows: [[String?]] = [[
            "formats", String(facts.formats.readable), String(facts.formats.legacy),
            facts.paletteBlockIDs.sorted().joined(separator: ","),
        ]]
        for (index, sample) in cases.enumerated() {
            let chunk = chunks[ChunkPosition(x: index % 32, z: index / 32)]
            rows.append([
                sample.id, chunk == nil ? "unreadable" : "readable", String(facts.inhabitedTimes[index]),
                numericText(chunk?.position.x), numericText(chunk?.position.z),
                chunk?.sampledBiome, chunk?.biomes.joined(separator: ","),
            ])
        }
        #expect(rows.count == 435)
        try check(rows, version: RegionFacts.interpretationVersion,
                  baselines: [regionFacts30: "1b92386b70f6cb06a87b809939cefe34a164592c22b53f8e11d0a9616eca2374",
                              regionFacts31: "1b92386b70f6cb06a87b809939cefe34a164592c22b53f8e11d0a9616eca2374",
                              regionFacts32: "1b92386b70f6cb06a87b809939cefe34a164592c22b53f8e11d0a9616eca2374",
                              regionFacts33: "1b92386b70f6cb06a87b809939cefe34a164592c22b53f8e11d0a9616eca2374",
                              regionFacts34: "1b92386b70f6cb06a87b809939cefe34a164592c22b53f8e11d0a9616eca2374",
                              regionFacts35: "1b92386b70f6cb06a87b809939cefe34a164592c22b53f8e11d0a9616eca2374"],
                  propertyListBaselines: [regionFacts36: "cfb7a6f004823dca53db761ee7d2c3a2541f12c997377bad10ec6946387486d6",
                                          regionFacts36Terrain3: "cfb7a6f004823dca53db761ee7d2c3a2541f12c997377bad10ec6946387486d6",
                                          regionFacts36Terrain4: "cfb7a6f004823dca53db761ee7d2c3a2541f12c997377bad10ec6946387486d6",
                                          regionFacts36Terrain5: "cfb7a6f004823dca53db761ee7d2c3a2541f12c997377bad10ec6946387486d6",
                                          regionFacts37: "cfb7a6f004823dca53db761ee7d2c3a2541f12c997377bad10ec6946387486d6",
                                          regionFacts37Terrain5: "cfb7a6f004823dca53db761ee7d2c3a2541f12c997377bad10ec6946387486d6",
                                          regionFacts39Terrain5: "cfb7a6f004823dca53db761ee7d2c3a2541f12c997377bad10ec6946387486d6",
                                          regionFacts38: "cfb7a6f004823dca53db761ee7d2c3a2541f12c997377bad10ec6946387486d6",
                                          regionFacts38Terrain5: "cfb7a6f004823dca53db761ee7d2c3a2541f12c997377bad10ec6946387486d6",
                                          regionFacts40Terrain5: "cfb7a6f004823dca53db761ee7d2c3a2541f12c997377bad10ec6946387486d6",
                                          regionFacts40Terrain5b: "cfb7a6f004823dca53db761ee7d2c3a2541f12c997377bad10ec6946387486d6"])
    }

    @Test func blockCountArchiveOutputMatchesItsRevision() throws {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let dimension = Dimension(id: "example:world", url: root)
        try BlockCountFixture.writeMixedRegion(in: dimension)
        let counts = try dimension.countBlocks(region: BlockCountFixture.region, matching: BlockCountFixture.ids)
        // Independently reconstructed from the fixture's expected counts on #359/6919625016.
        let version = InterpretationVersion(domain: "blockCounts", revision: 1, generatedFacts: "", dependencies: [terrain2])
        // The archive embeds its interpretation identity, which includes the terrain revision.
        let versionTerrain3 = InterpretationVersion(domain: "blockCounts", revision: 1, generatedFacts: "",
                                                    dependencies: [terrain3])
        let versionTerrain4 = InterpretationVersion(domain: "blockCounts", revision: 1, generatedFacts: "",
                                                    dependencies: [terrain4])
        let versionTerrain5 = InterpretationVersion(domain: "blockCounts", revision: 1, generatedFacts: "",
                                                    dependencies: [terrain5])
        let versionTerrain5b = InterpretationVersion(domain: "blockCounts", revision: 1, generatedFacts: "",
                                                    dependencies: [terrain5b])
        try check(counts, version: RegionBlockCounts.interpretationVersion, baselines: [:],
                  propertyListBaselines: [version: "c910ab79f831d6cdee938eeafdd40a9043fcd43bb0d935348321024a6e244861",
                                          versionTerrain3: "6e67a720ec090dd82277ee507475f0a4643c67088c99566f5f51736c02c1a854",
                                          versionTerrain4: "861ffde92592f5b81ecbff1043a6331c0bd9042dcef1f06003826dcb6d6bd312",
                                          versionTerrain5: "8522bff950ea81058b677e9462f7cb29853d21b2ba32a3de273bbd06eaaad050",
                                          versionTerrain5b: "ff46204b547bc95e2eb7ad6ddff4882d04041880bb6166076ddcb351b7651b0a"])
    }

    private struct MaterialOutput: Encodable {
        let texture: String
        let translucent: Bool
        let tint: Int?
        let uv: [Float]
        let faceRotation: Int
        let modelRotation: [Int]
        let uvLock: Bool
    }

    private struct AssetOutput: Encodable {
        let material: MaterialOutput
        let biome: BiomeDefinition
        let mapColors: [[UInt8]?]
    }

    @Test func assetOutputMatchesItsRevision() throws {
        let reader = try #require(GameAssets(data: Data(TestZIP.zip([
            .init(path: "version.json", text: #"{"id":"fixture","world_version":5023}"#),
            .init(path: "assets/example/blockstates/test.json",
                  text: #"{"variants":{"axis=x":{"model":"example:block/child","y":450,"uvlock":true}}}"#),
            .init(path: "assets/example/models/block/base.json", text:
                ##"{"textures":{"top":"block/old"},"elements":[{"from":[0,0,0],"to":[16,16,16],"faces":{"up":{"texture":"#top","tintindex":0,"uv":[1,2,13,14],"rotation":-90}}}]}"##),
            .init(path: "assets/example/models/block/child.json", text:
                #"{"parent":"example:block/base","textures":{"top":{"sprite":"example:block/new","force_translucent":true}}}"#),
            .init(path: "data/example/worldgen/biome/tinted.json", text:
                ##"{"temperature":0.8,"downfall":0.4,"effects":{"water_color":"#123456","grass_color":[0.1,0.5,1.0],"foliage_color":7654321,"grass_color_modifier":"dark_forest"}}"##),
        ]))))
        let block = try #require(reader.blockModel(for: .init("example:test", properties: ["axis": "x"])))
        let choice = try #require(block.parts.first?.alternatives.first)
        guard case .elements(let elements) = choice.model.geometry else {
            Issue.record("The fixed fixture must resolve model elements"); return
        }
        let face = try #require(elements.first?.faces[.up])
        let material = MaterialOutput(texture: face.material.texture.description,
            translucent: face.material.forceTranslucent, tint: face.tintIndex,
            uv: [face.uv.x, face.uv.y, face.uv.z, face.uv.w], faceRotation: face.rotation,
            modelRotation: [choice.rotation.x, choice.rotation.y, choice.rotation.z], uvLock: choice.uvLock)
        let biome = try #require(reader.biomeDefinition("example:tinted"))
        let colors = (0..<256).map { MapItem.rgb(forColor: UInt8($0)).map { [$0.red, $0.green, $0.blue] } }
        try check(AssetOutput(material: material, biome: biome, mapColors: colors),
                  version: GameAssets.interpretationVersion,
                  baselines: [assets1: "21b2a5cfcac1160d1035ff73771e624da71c7db8c44def3326cdb04657f8dae4",
                              assets2: "21b2a5cfcac1160d1035ff73771e624da71c7db8c44def3326cdb04657f8dae4",
                              assets2VillagerDefaults: "21b2a5cfcac1160d1035ff73771e624da71c7db8c44def3326cdb04657f8dae4",
                              assets3: "21b2a5cfcac1160d1035ff73771e624da71c7db8c44def3326cdb04657f8dae4",
                              assets3b: "21b2a5cfcac1160d1035ff73771e624da71c7db8c44def3326cdb04657f8dae4",
                              assets3c: "21b2a5cfcac1160d1035ff73771e624da71c7db8c44def3326cdb04657f8dae4",
                              assets3d: "21b2a5cfcac1160d1035ff73771e624da71c7db8c44def3326cdb04657f8dae4",
                              assets3e: "21b2a5cfcac1160d1035ff73771e624da71c7db8c44def3326cdb04657f8dae4"],
                  propertyListBaselines: [assets2VillagerDefaults: "b9fafe7a17f775ca987442a329517cb6d37a0296da846902ebd13a233ab7ea59",
                                          assets3: "b9fafe7a17f775ca987442a329517cb6d37a0296da846902ebd13a233ab7ea59",
                                          assets3b: "b9fafe7a17f775ca987442a329517cb6d37a0296da846902ebd13a233ab7ea59",
                                          assets3c: "b9fafe7a17f775ca987442a329517cb6d37a0296da846902ebd13a233ab7ea59",
                                          assets3d: "b9fafe7a17f775ca987442a329517cb6d37a0296da846902ebd13a233ab7ea59",
                                          assets3e: "b9fafe7a17f775ca987442a329517cb6d37a0296da846902ebd13a233ab7ea59"])
    }
}
