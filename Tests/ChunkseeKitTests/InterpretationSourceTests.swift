import CryptoKit
import Foundation
import Testing
@testable import ChunkseeKit

/// Output fixtures cannot exercise every reader path. Source changes therefore also
/// require an explicit review of the cache contract, including unchanged meaning.
@Suite struct InterpretationSourceTests {
    @Test(arguments: [RegionFacts.interpretationVersion, RegionBlockCounts.interpretationVersion])
    func cachedReaderSourceHasAReviewedContract(version: InterpretationVersion) throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let files = try sourceFiles(at: root)
        let digest = try InterpretationKey.identity(of: files)
        #expect(reviewedSources[version]?.contains(digest) == true,
                """
                Review the complete \(version.domain) contract and add its reviewed source fingerprint,
                including after a revision bump. Source SHA-256: \(digest)
                """)
    }

    /// Keep earlier snapshots. A source-only refactor can keep the contract only after
    /// review establishes unchanged meaning; a reader change still needs its revision.
    private var reviewedSources: [InterpretationVersion: Set<String>] {
        let terrain = InterpretationVersion(domain: "terrain", revision: 2,
            generatedFacts: "ecf3d4cb262728a6dc1418c48cb262fa32d4415dcdb64287ea520c87ba1b8702",
            dependencies: [])
        let regionFacts = InterpretationVersion(domain: "regionFacts", revision: 33,
            generatedFacts: "6afb63a4e924041cd0ea6d94cd632680b32fa2cae558224f66fe6d62ac54b287",
            dependencies: [terrain])
        let regionFacts34 = InterpretationVersion(domain: "regionFacts", revision: 34,
            generatedFacts: "5c5168ccdb0d4407fc19f2e7decc7178dd453dd4a3327b4136e9bf2a44c99574",
            dependencies: [terrain])
        let regionFacts35 = InterpretationVersion(domain: "regionFacts", revision: 35,
            generatedFacts: "5c5168ccdb0d4407fc19f2e7decc7178dd453dd4a3327b4136e9bf2a44c99574",
            dependencies: [terrain])
        let regionFacts36 = InterpretationVersion(domain: "regionFacts", revision: 36,
            generatedFacts: "5c5168ccdb0d4407fc19f2e7decc7178dd453dd4a3327b4136e9bf2a44c99574",
            dependencies: [terrain])
        let blockCounts1 = InterpretationVersion(domain: "blockCounts", revision: 1,
            generatedFacts: "", dependencies: [terrain])
        let terrain3 = InterpretationVersion(domain: "terrain", revision: 3,
            generatedFacts: "ecf3d4cb262728a6dc1418c48cb262fa32d4415dcdb64287ea520c87ba1b8702",
            dependencies: [])
        let regionFacts36Terrain3 = InterpretationVersion(domain: "regionFacts", revision: 36,
            generatedFacts: "5c5168ccdb0d4407fc19f2e7decc7178dd453dd4a3327b4136e9bf2a44c99574",
            dependencies: [terrain3])
        let blockCounts1Terrain3 = InterpretationVersion(domain: "blockCounts", revision: 1,
            generatedFacts: "", dependencies: [terrain3])
        let terrain4 = InterpretationVersion(domain: "terrain", revision: 4,
            generatedFacts: "bf59cfb13ab554267afaad8c5a58fc79e18cb599c52460e71bcfb50c7687eb62",
            dependencies: [])
        let terrain5 = InterpretationVersion(domain: "terrain", revision: 5,
            generatedFacts: "85f78aa8d35baa1b1dd6d6bffd3842a1dd1e775015be541114fb51763860482d",
            dependencies: [])
        let terrain5b = InterpretationVersion(domain: "terrain", revision: 5,
            generatedFacts: "bc2f5959b7f482b516b8f2077cc3c21b4956b8e67d65c427962eae9b79e8a40b",
            dependencies: [])
        let regionFacts36Terrain4 = InterpretationVersion(domain: "regionFacts", revision: 36,
            generatedFacts: "412ce1fc4aa40d28c2918dd6a89949f11fb9903fad7e28d318d6543a2da6484e",
            dependencies: [terrain4])
        let regionFacts36Terrain5 = InterpretationVersion(domain: "regionFacts", revision: 36,
            generatedFacts: "dd3c6821ea335e14f2b28ecc0ed030ca1c46f2972f47a9022337b65426680aa7",
            dependencies: [terrain5])
        let regionFacts37 = InterpretationVersion(domain: "regionFacts", revision: 37,
            generatedFacts: "412ce1fc4aa40d28c2918dd6a89949f11fb9903fad7e28d318d6543a2da6484e",
            dependencies: [terrain4])
        let regionFacts37Terrain5 = InterpretationVersion(domain: "regionFacts", revision: 37,
            generatedFacts: "dd3c6821ea335e14f2b28ecc0ed030ca1c46f2972f47a9022337b65426680aa7",
            dependencies: [terrain5])
        let regionFacts39Terrain5 = InterpretationVersion(domain: "regionFacts", revision: 39,
            generatedFacts: "dd3c6821ea335e14f2b28ecc0ed030ca1c46f2972f47a9022337b65426680aa7",
            dependencies: [terrain5])
        let regionFacts38 = InterpretationVersion(domain: "regionFacts", revision: 38,
            generatedFacts: "412ce1fc4aa40d28c2918dd6a89949f11fb9903fad7e28d318d6543a2da6484e",
            dependencies: [terrain4])
        let regionFacts38Terrain5 = InterpretationVersion(domain: "regionFacts", revision: 38,
            generatedFacts: "dd3c6821ea335e14f2b28ecc0ed030ca1c46f2972f47a9022337b65426680aa7",
            dependencies: [terrain5])
        let regionFacts40Terrain5 = InterpretationVersion(domain: "regionFacts", revision: 40,
            generatedFacts: "dd3c6821ea335e14f2b28ecc0ed030ca1c46f2972f47a9022337b65426680aa7",
            dependencies: [terrain5])
        let regionFacts40Terrain5b = InterpretationVersion(domain: "regionFacts", revision: 40,
            generatedFacts: "0b2db5954a90d6542fe5cdfb51b0b1cd22e6b6f9b27a206e0f123eb715f6e9d7",
            dependencies: [terrain5b])
        let blockCounts1Terrain4 = InterpretationVersion(domain: "blockCounts", revision: 1,
            generatedFacts: "", dependencies: [terrain4])
        let blockCounts1Terrain5 = InterpretationVersion(domain: "blockCounts", revision: 1,
            generatedFacts: "", dependencies: [terrain5])
        let blockCounts1Terrain5b = InterpretationVersion(domain: "blockCounts", revision: 1,
            generatedFacts: "", dependencies: [terrain5b])
        return [
            // Published source 30e2b22861a92da0fed92aa518340d617b850da9.
            regionFacts: ["c05630d57eee90a0d9d3ae21a7469f1207d793fa99b4762f9258fa665fa94cd0"],
            // Published source 4b8e4b9795e0e71a785a4f25b58786af23d0b2fc.
            regionFacts34: ["3ed0c074b4ef384408d82044c2e8f2de72d54093d8c48f7b485584e61c4cd004"],
            // Source a36a7d6a1e307ae2d9aa45a855938736f7f160d0 and the documentation-only F574
            // correction, independently reviewed on #357. Both retain the revision-35 contract.
            regionFacts35: [
                "438ed31afd03de0227db610f9a4cc37c1cadb9ca65ca44c97e979d05626566e7",
                "ac0b6d32689f5780001382fffea3b7ebbb8ae5cba77e6e909ed7e991b07f0bc9",
            ],
            // Both contracts independently approved at 68844db on #359/6919625016.
            // Folder-discovery status at f67a0dd changes neither cached output; both contracts
            // independently approved on #363/6923420688, with the fingerprint reproduced.
            // Declaration cleanup at 7af4586 changes neither cached output; both contracts
            // independently approved on #360/6931158790.
            // Selective contents queries at 93181a8 leave both cached readers unchanged;
            // both contracts independently approved on #360/6931548376.
            // Portal convenience-reader errors at 9924ee8 do not reach either cached reader;
            // both contracts independently approved on #370/6940477263.
            regionFacts36: [
                "f7bd5746857c071c6c30aabb2574a16f3dec37eaa23b9d8cf8f2d16fa0e8d704",
                "1afee1b98ad4077e0632b43c7761dd5cf8b9a77474a41033319e475e3af6f1da",
                "57fe841781d121f9c5f5c10ec32b85476d0d2f976e2854e531fc948a718f79f7",
                "0d88602f60e823c87849220945d062330ab9ec72d67346c89acb40fbe6e33c8b",
                "f297e6792f8f5fae732873fa242bcd2038a7242446790f7cfb18fb03bb918be9",
            ],
            blockCounts1: [
                "f7bd5746857c071c6c30aabb2574a16f3dec37eaa23b9d8cf8f2d16fa0e8d704",
                "1afee1b98ad4077e0632b43c7761dd5cf8b9a77474a41033319e475e3af6f1da",
                "57fe841781d121f9c5f5c10ec32b85476d0d2f976e2854e531fc948a718f79f7",
                "0d88602f60e823c87849220945d062330ab9ec72d67346c89acb40fbe6e33c8b",
                "f297e6792f8f5fae732873fa242bcd2038a7242446790f7cfb18fb03bb918be9",
            ],
            // One-name biome palettes follow the chunk's saved status spelling (#217). Neither
            // cached reader reads the layout; both inherit terrain revision 3.
            regionFacts36Terrain3: ["b78e89f1c4c25528c356809f4f15e06d86e8fa4f13dbf9c3eccb699447c7b30a"],
            blockCounts1Terrain3: ["b78e89f1c4c25528c356809f4f15e06d86e8fa4f13dbf9c3eccb699447c7b30a"],
            // Minecraft 26.4 (#217): regenerated facts; terrain revision 4 follows the game's textual
            // namespace rule in save upgrades. Both cached readers inherit it.
            // The macOS 27.3 minimum (#383) changes only Package.swift's platforms; neither cached
            // reader's output or meaning changes.
            regionFacts36Terrain4: [
                "a0f3c7f8fb00fca510fb3900aca7c1da7a75a2575bb9425f731ef3a58779a86b",
                "0094583679866c426b704325a62f1c501adc245f62ac2c5bac80efd68aa7ea4f",
                "db28fd9b7eb18d8a488243be3926363e8f557002fa8f7221cc917ef603f6d3f7",
                "204bc4b25bd5097cafb1963f6fa1f5aa45440968e6dc9bd27bc703a1543b3a2f",
                "c53352c1e84c899190ac68ac80a6125841ae30e6787c1f78ff9c309aa0aaaa66",
                "7e1ac346a53fc7a9009d78242d3fc34ac65768f29d4917d009617fab8f897814",
                "03e9eac79df8b21286632baf2c358f9a7cf13d9a928cbca983235bf93873a649",
                "8010241249e524e93a9e4a78c178588dd94eb8b580a1b47bd43b56e1865fddb5",
                "ad759f1071a4965d22b735eff4610e392fc9e25eeb2dc89276e061b0b3b7c145",
                "91cee82c98fa0797db81ab5f6f1d4b81dc828da7b49c2f7cd48c8bcce06bb66b",
                "e58a087b3a232b515f86f558d5e78b603ec9a972744a236faec05e086e34ef2b",
                "82f311e31d769f49c8e4ba301ea05bcbf9dbd36d4b1642f6b6941f6143da06bb",
                "a2c2538535dcadb1564e394795f40c4ada70f9ee3b2bf0537d43e4f66e65fd75",
                "c37d3831998a7c41127093764953774b67ffd8fefe9b57d7e362f43fea8ac1f7",
                "f136b5af4e1d2f3a45ec40dd69936dee0821407d621f771c7ae4c6cf4f8e206c",
                "a934b661f9310335f2c69eda16eb62ef285262c05925ae58c56c51c5cbd8d72c",
            ],
            blockCounts1Terrain4: [
                "a0f3c7f8fb00fca510fb3900aca7c1da7a75a2575bb9425f731ef3a58779a86b",
                "0094583679866c426b704325a62f1c501adc245f62ac2c5bac80efd68aa7ea4f",
                "db28fd9b7eb18d8a488243be3926363e8f557002fa8f7221cc917ef603f6d3f7",
                "204bc4b25bd5097cafb1963f6fa1f5aa45440968e6dc9bd27bc703a1543b3a2f",
                "c53352c1e84c899190ac68ac80a6125841ae30e6787c1f78ff9c309aa0aaaa66",
                "7e1ac346a53fc7a9009d78242d3fc34ac65768f29d4917d009617fab8f897814",
                "03e9eac79df8b21286632baf2c358f9a7cf13d9a928cbca983235bf93873a649",
                "8010241249e524e93a9e4a78c178588dd94eb8b580a1b47bd43b56e1865fddb5",
                "ad759f1071a4965d22b735eff4610e392fc9e25eeb2dc89276e061b0b3b7c145",
                "91cee82c98fa0797db81ab5f6f1d4b81dc828da7b49c2f7cd48c8bcce06bb66b",
                "e58a087b3a232b515f86f558d5e78b603ec9a972744a236faec05e086e34ef2b",
                "82f311e31d769f49c8e4ba301ea05bcbf9dbd36d4b1642f6b6941f6143da06bb",
                "a2c2538535dcadb1564e394795f40c4ada70f9ee3b2bf0537d43e4f66e65fd75",
                "c37d3831998a7c41127093764953774b67ffd8fefe9b57d7e362f43fea8ac1f7",
                "f136b5af4e1d2f3a45ec40dd69936dee0821407d621f771c7ae4c6cf4f8e206c",
                "a934b661f9310335f2c69eda16eb62ef285262c05925ae58c56c51c5cbd8d72c",
                "cf9deae414d049257c8ffc739a81788f7d4e3a64a8c448ca5c2ad4b6dc768979",
                "46b3c3ca1140a841bddf66d99b9750ffc18b0365f47b6035c1a6f7c647a75ae7",
                "40a3b9d714fa20f7a402ed62e702eca98098d2c38f74b39b561e33ba3670e3b5",
                "d01e8e8163a2c6253d8e29371a090acfdf76d17d815ca75e5d72f542044d2035",
            ],
            // Finished chunks that Minecraft upgraded but hasn't loaded since count as finished, and their biomes
            // come from noise_biomes when 26.4 moved them there. Terrain revision 5 records both; the cached readers
            // keep only finished chunks, so they inherit it.
            // Older tag folder names (#371) only change which tag files are found. Neither cached reader
            // reads tags.
            // Older advancement folders (#386) use the same owner; neither cached reader reads advancements.
            // Readers of one opened region file (#399) moved the same loops out of the readers that take coordinates.
            // Neither cached reader uses them, and `visitRegionChunks`, which both use, is unchanged.
            // A region number too large to name an external chunk's file is now an error, not a trap. Both cached
            // readers refuse such a region before reading it.
            // A folder listing also names external chunk files, and one rule makes and reads those names. Both cached readers
            // build the same name for the same chunk as before.
            // Region files opened for a few chunks (fahlman/Chunksee#28) share one reader; the scans still
            // copy whole files, and every chunk decodes to the same NBT.
            // level.dat and player files fall back to the game's previous save (BackedUpFile). No regional reader
            // or its output changes, so neither revision moves.
            // World.seed() also reads RandomSeed, where worlds from before 1.16 keep it. No regional reader uses the
            // seed, so neither revision moves.
            // World.gameRules() also reads game_rules in level.dat, where 1.21.11 keeps them. No regional reader uses game
            // rules, so neither revision moves.
            regionFacts36Terrain5: [
                "a2977005d8f4eca533ff280422916dc63d624f7ff6af0da47fae43e6078d9e59",
                "61a18b5c5c62eeee708edf71a9380d56b06db46336dd7e2089fa421d4a7bfc01",
                "1e4d29ea7234f9ea81265201192205fbafa575b645b21d076312d8df4b5b2895",
                "6b1752a8d6eccd1b98b49873e3ee56bf147c87decae6f1352d03e6ce895a72bd",
                "388e7af22ce4f738043f53704006362607829a45498444111fd00ffb524dad88",
                "661ae0cf5c6eea72de5f9a6ff21fdc35eb7b6ab93389c48e1f842a95d74a34d9",
                "80655266f315bdb31f757865dc4fb9c5630b66f75d9c0410bd2cc84b6144c7b5",
                "4dc9c569339eae3eddd317dc6d476f5535192c95a0ccf069440ab61893bbf8c7",
                "9e2650a44ce7439047852a82b58dde508b11216eaa60e196736f580de03845d6",
                "a14cfea8de9f51a97d7cb39333fd1877260d4a98586f2ffd6bf6b254ac1f9570",
                "94ea70f9c8b7d75622409dd02dd7237e5c63db95631211a1134daab6b68169f9",
                "163c3df97b635dde0663c52aef3e2d997b5339a93a4d83b46c33d7457ca2fd03",
                "55bab3cc9911b6f9522136b9ae348aad9e29ad6308b281ecee64934e5bed9f2d",
            ],
            blockCounts1Terrain5: [
                "a2977005d8f4eca533ff280422916dc63d624f7ff6af0da47fae43e6078d9e59",
                "61a18b5c5c62eeee708edf71a9380d56b06db46336dd7e2089fa421d4a7bfc01",
                "1e4d29ea7234f9ea81265201192205fbafa575b645b21d076312d8df4b5b2895",
                "6b1752a8d6eccd1b98b49873e3ee56bf147c87decae6f1352d03e6ce895a72bd",
                "388e7af22ce4f738043f53704006362607829a45498444111fd00ffb524dad88",
                "661ae0cf5c6eea72de5f9a6ff21fdc35eb7b6ab93389c48e1f842a95d74a34d9",
                "80655266f315bdb31f757865dc4fb9c5630b66f75d9c0410bd2cc84b6144c7b5",
                "4dc9c569339eae3eddd317dc6d476f5535192c95a0ccf069440ab61893bbf8c7",
                "9e2650a44ce7439047852a82b58dde508b11216eaa60e196736f580de03845d6",
                "a14cfea8de9f51a97d7cb39333fd1877260d4a98586f2ffd6bf6b254ac1f9570",
                "94ea70f9c8b7d75622409dd02dd7237e5c63db95631211a1134daab6b68169f9",
                "163c3df97b635dde0663c52aef3e2d997b5339a93a4d83b46c33d7457ca2fd03",
                "55bab3cc9911b6f9522136b9ae348aad9e29ad6308b281ecee64934e5bed9f2d",
                "e65dca2a6c6d2d3354289dca09e872c7ac1e3322fa97d67e6ebdc6e52a1730e6",
                "b3cd0cdde587d1f09a5fb4ae1f41bbc88f186bc14f7bec529675d60dbe525662",
                "4b6d038caba015d35c4c84616cc86b19967ca0b132a2a68488a15545f804397a",
                "be0468dfee0dd12e5deba607e8e8d2dcf2a766626507f5c8042a4fd4af36434a",
                "e949950d5a71e1866f7375494d4541df48f9526329ac9206a86c191ba8744c01",
                "06ffc52854a0395f63776011535c4d8084cf3f2e47b99e5e9cd9496ff6c3df74",
                "f5fa9c5e41ea3280d3f72dfc1a75a9255c379266d9d78dd444ac5616c913fcbd",
                "4c1651b3d18d9c472030475ab15533c812269d27fa8cfb325bc82014a1684ee9",
                "c09a1283532a834a03af155da72970c122522960ecf737fa1017945937e6fcec",
                "dedebbe2b9ea9625461fcbe90284f7bf3ccea6ba652dbc9c4ccb05ba7ea8d862",
            ],
            // Region facts revision 37 was used only while #417 was in review, and its baby state changed twice.
            // Both sources below read a tadpole as an adult. The one between them and the next review, 40a3b9d7 (8ad99011),
            // was once listed as their equal, but it wasn't: it gave a tadpole nil. It stays here as history only.
            regionFacts37: [
                "cf9deae414d049257c8ffc739a81788f7d4e3a64a8c448ca5c2ad4b6dc768979",
                "46b3c3ca1140a841bddf66d99b9750ffc18b0365f47b6035c1a6f7c647a75ae7",
            ],
            // Here a tadpole gives nil, but so does a mob whose baby flag stands beside ForcedAge without an age.
            regionFacts37Terrain5: [
                "e65dca2a6c6d2d3354289dca09e872c7ac1e3322fa97d67e6ebdc6e52a1730e6",
            ],
            // Region facts revision 39 adds a mob's sound type, baby state and anger
            // (fahlman/Chunksee#16). Block counts read no mobs and keep their revision.
            regionFacts39Terrain5: ["b3cd0cdde587d1f09a5fb4ae1f41bbc88f186bc14f7bec529675d60dbe525662"],
            // Region facts revision 38 was used only while #418 was in review. It missed portal blocks saved without a
            // namespace, and its baby state is revision 37's.
            regionFacts38: [
                "d01e8e8163a2c6253d8e29371a090acfdf76d17d815ca75e5d72f542044d2035",
            ],
            regionFacts38Terrain5: [
                "4b6d038caba015d35c4c84616cc86b19967ca0b132a2a68488a15545f804397a",
            ],
            // Region facts revision 40 adds End portal frames, portal blocks and gateways
            // (fahlman/Chunksee#32). Block counts read none of them.
            // Listing folders through one rule changes neither cached reader: a region folder that can't be listed
            // still has no files and says so. That now includes a link whose target is gone, and a current folder that is
            // blocked is no longer replaced by an older one. What is read from a region file, and how, is the same.
            // Dimensions that enabled packs define change neither cached reader, which take no dimension
            // settings; a client's chosen height is part of the stored options.
            // Packs can define dimensions for a world without a saved list too; neither cached reader takes them.
            regionFacts40Terrain5: [
                "be0468dfee0dd12e5deba607e8e8d2dcf2a766626507f5c8042a4fd4af36434a",
                "e949950d5a71e1866f7375494d4541df48f9526329ac9206a86c191ba8744c01",
                "06ffc52854a0395f63776011535c4d8084cf3f2e47b99e5e9cd9496ff6c3df74",
                "f5fa9c5e41ea3280d3f72dfc1a75a9255c379266d9d78dd444ac5616c913fcbd",
                "4c1651b3d18d9c472030475ab15533c812269d27fa8cfb325bc82014a1684ee9",
                "c09a1283532a834a03af155da72970c122522960ecf737fa1017945937e6fcec",
                "dedebbe2b9ea9625461fcbe90284f7bf3ccea6ba652dbc9c4ccb05ba7ea8d862",
            ],
            // Generated files name the tool's folder instead of the removed Python script (#377). No game fact
            // changes, so both cached readers find the same as before. The generated files' identities do change.
            // A stored archive holds the identities it was made with, so both archives' digests in
            // `InterpretationOutputTests` change too, and one from before is refused.
            // World-border units (#222); neither cached reader reads the border.
            // An older border without a saved target (#222); neither cached reader reads the border.
            regionFacts40Terrain5b: [
                "7bebdb5c7acdba1c6b8ae8d7851fa202d829e2167f3058d106268c38e01fbdad",
                "899432807628383c83255eec68f10bbe61c8583e9ba683e00a6bdf67995a08b6",
                "3fb3cafe41b1236e6eecb9289bd82506945555905fa73c7ece1dcac0f83900d3",
            ],
            blockCounts1Terrain5b: [
                "7bebdb5c7acdba1c6b8ae8d7851fa202d829e2167f3058d106268c38e01fbdad",
                "899432807628383c83255eec68f10bbe61c8583e9ba683e00a6bdf67995a08b6",
                "3fb3cafe41b1236e6eecb9289bd82506945555905fa73c7ece1dcac0f83900d3",
            ],
        ]
    }

    private func sourceFiles(at root: URL) throws -> [String: String] {
        let manager = FileManager.default
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey]
        var files: [String: String] = [:]

        func include(_ url: URL) throws {
            let values = try url.resourceValues(forKeys: keys)
            try #require(values.isSymbolicLink == false)
            if values.isDirectory == true {
                for child in try manager.contentsOfDirectory(at: url,
                    includingPropertiesForKeys: Array(keys), options: .skipsHiddenFiles) {
                    try include(child)
                }
            } else {
                try #require(values.isRegularFile == true && url.path.hasPrefix(root.path + "/"))
                let relative = String(url.path.dropFirst(root.path.count + 1))
                let data = try Data(contentsOf: url)
                files[relative] = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            }
        }

        // Cover complete current dependency roots for both contracts, including generated sources.
        // Each core edit requires a decision for regionFacts and blockCounts independently,
        // even when the same digest witnesses both. This requests review instead of keeping a
        // field or file allowlist that could miss the next cached reader.
        try include(root.appendingPathComponent("Package.swift"))
        try include(root.appendingPathComponent("Sources/ChunkseeKit", isDirectory: true))
        try include(root.appendingPathComponent("Sources/CZlib", isDirectory: true))
        try #require(!files.isEmpty)
        return files
    }
}
