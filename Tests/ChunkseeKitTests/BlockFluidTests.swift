import ChunkseeKitTestSupport
import ChunkseeKit
import Foundation
import Testing

@Suite struct BlockFluidTests {
    /// The default is the latest release's vanilla water tag; older releases also listed flowing_water.
    private func tag(_ values: [String] = ["water"]) throws -> GameTag {
        let json = String(decoding: try JSONSerialization.data(withJSONObject: ["values": values]), as: UTF8.self)
        let assets = try #require(GameAssets(data: Data(TestZIP.zip([
            .init(path: "version.json", text: #"{"id":"unfamiliar","world_version":1}"#),
            .init(path: "data/minecraft/tags/fluid/water.json", text: json)
        ]))))
        return try #require(try assets.tag("water", in: "fluid"))
    }

    @Test func waterPlantsAndOmittedWaterloggedDefaultsUseTheGameState() throws {
        let water = try tag()
        for id in ["water", "bubble_column", "kelp", "kelp_plant", "seagrass", "tall_seagrass",
                   "tube_coral", "brain_coral_fan", "fire_coral_wall_fan", "conduit", "sea_pickle"] {
            #expect(BlockState(id).containsFluid(in: water) == true, "\(id)")
        }
        for id in ["stone", "oak_stairs", "oak_slab", "oak_leaves", "lava", "air"] {
            #expect(BlockState(id).containsFluid(in: water) == false, "\(id)")
        }
        for level in 0...15 {
            #expect(BlockState("water", properties: ["level": String(level)]).containsFluid(in: water) == true)
        }
    }

    @Test func savedWaterloggingOverridesDefaultsWithoutHidingIndependentFacts() throws {
        let water = try tag()
        #expect(BlockState("oak_stairs", properties: ["waterlogged": "true"]).containsFluid(in: water) == true)
        #expect(BlockState("conduit", properties: ["waterlogged": "false"]).containsFluid(in: water) == false)
        #expect(BlockState("oak_stairs", properties: ["waterlogged": "invalid"]).containsFluid(in: water) == nil)
        #expect(BlockState("oak_stairs", properties: ["waterlogged": "invalid"]).hasSolidUpperFace == false)
        let unknownHalf = BlockState("oak_stairs", properties: ["half": "invalid", "waterlogged": "true"])
        #expect(unknownHalf.containsFluid(in: water) == true && unknownHalf.hasSolidUpperFace == nil)
        #expect(BlockState("kelp", properties: ["age": "invalid"]).containsFluid(in: water) == true)
        #expect(BlockState("stone", properties: ["waterlogged": "true"]).containsFluid(in: water) == false)
    }

    @Test func solidUpperFacesUseSupportShapesRatherThanWaterOrTextureOpacity() throws {
        let water = try tag()
        for half in ["bottom", "top"] {
            let stair = BlockState("oak_stairs", properties: ["half": half, "waterlogged": "true"])
            #expect(stair.containsFluid(in: water) == true)
            #expect(stair.hasSolidUpperFace == (half == "top"))
        }
        for type in ["bottom", "top", "double"] {
            #expect(BlockState("oak_slab", properties: ["type": type]).hasSolidUpperFace == (type != "bottom"))
        }
        #expect(BlockState("stone").hasSolidUpperFace == true)
        #expect(BlockState("glass").hasSolidUpperFace == true)
        #expect(BlockState("water").hasSolidUpperFace == false)
        #expect(BlockState("tube_coral").hasSolidUpperFace == false)
        // These support shapes need a block entity or world context, absent from a saved state.
        #expect(BlockState("shulker_box").hasSolidUpperFace == nil)
        #expect(BlockState("moving_piston").hasSolidUpperFace == nil)
        #expect(BlockState("shulker_box").containsFluid(in: nil) == false)
    }

    /// The game registers every water level as minecraft:water (and lava as minecraft:lava), with
    /// a separate source property. Older vanilla tags that also list the flowing IDs still match,
    /// and a pack naming only the removed flowing ID matches nothing, as in the game (#217).
    /// GameTagTests covers the same rule through pack composition over either game's base tag.
    @Test func everyFluidLevelUsesTheRegisteredFluid() throws {
        let water = try tag(), olderWater = try tag(["water", "flowing_water"])
        let lava = try tag(["lava"]), olderLava = try tag(["lava", "flowing_lava"])
        let onlyFlowing = try tag(["flowing_water"])
        for level in (0...15).map(String.init) {
            let waterState = BlockState("water", properties: ["level": level])
            let lavaState = BlockState("lava", properties: ["level": level])
            #expect(waterState.containsFluid(in: water) == true && waterState.containsFluid(in: olderWater) == true)
            #expect(lavaState.containsFluid(in: lava) == true && lavaState.containsFluid(in: olderLava) == true)
            #expect(waterState.containsFluid(in: onlyFlowing) == false)
            #expect(lavaState.containsFluid(in: water) == false)
        }
    }

    /// The final game's plains_fountain_01 template places one source, eight level-1 and eight
    /// level-8 water blocks; with the release's own tag all 17 are water.
    @Test func villageFountainWaterIsAllWater() throws {
        let water = try tag()
        let levels = ["0"] + Array(repeating: "1", count: 8) + Array(repeating: "8", count: 8)
        #expect(levels.count == 17)
        #expect(levels.allSatisfy { BlockState("water", properties: ["level": $0]).containsFluid(in: water) == true })
    }

    /// A slab block new to the latest release holds water like every other slab (#217).
    @Test func calciteSlabHoldsWaterLikeOtherSlabs() throws {
        let water = try tag()
        let wetBottom = BlockState("calcite_slab", properties: ["type": "bottom", "waterlogged": "true"])
        let dryBottom = BlockState("calcite_slab", properties: ["type": "bottom", "waterlogged": "false"])
        let wetTop = BlockState("calcite_slab", properties: ["type": "top", "waterlogged": "true"])
        #expect(wetBottom.containsFluid(in: water) == true && wetBottom.hasSolidUpperFace == false)
        #expect(dryBottom.containsFluid(in: water) == false && dryBottom.hasSolidUpperFace == false)
        #expect(wetTop.containsFluid(in: water) == true && wetTop.hasSolidUpperFace == true)
    }

    @Test func runtimeTagsDecideMembershipAndMissingFactsStayUnknown() throws {
        let ordinary = try tag(), changed = try tag(["lava", "flowing_lava"]), empty = try tag([])
        #expect(BlockState("water").containsFluid(in: ordinary) == true)
        #expect(BlockState("water").containsFluid(in: changed) == false)
        #expect(BlockState("lava").containsFluid(in: changed) == true)
        #expect(BlockState("water").containsFluid(in: empty) == false)
        #expect(BlockState("water").containsFluid(in: nil) == nil)
        #expect(BlockState("stone").containsFluid(in: nil) == false)
        // Every legal level holds the same registered fluid, so level does not decide membership and
        // an impossible one is ignored like any other independent property.
        #expect(BlockState("water", properties: ["level": "16"]).containsFluid(in: ordinary) == true)
        for id in ["pack:unfamiliar", "minecraft:unfamiliar"] {
            let state = BlockState(id, properties: ["waterlogged": "true"])
            #expect(state.containsFluid(in: ordinary) == nil && state.hasSolidUpperFace == nil)
        }
        for id in ["water", ":water", "minecraft:water"] {
            #expect(BlockState(id).containsFluid(in: ordinary) == true)
        }
    }
}
