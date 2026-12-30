import ToolSupport

/// What the extractors read from one release's own code.
package struct Extraction: Sendable {
    let facts: JSON
    let entities: JSON.Object
    /// What `askedFacts` gives.
    let asked: JSON

    package init(facts: JSON, entities: JSON, asked: JSON) throws {
        self.facts = facts
        self.entities = try entities.object
        self.asked = asked
    }
}

/// One kind of fact, and the files written from it.
struct FactCategory: Sendable {
    let name: String
    let files: @Sendable (Extraction) throws -> [SourceFile]

    init(_ name: String, _ files: @escaping @Sendable (Extraction) throws -> [SourceFile]) {
        self.name = name
        self.files = files
    }

    static let all = [
        FactCategory("dyes", dyeColors),
        FactCategory("mob_appearance", mobAppearance),
        FactCategory("creature_color_sources", creatureColors),
        FactCategory("enchantment_effect_formats", enchantmentEffects),
        FactCategory("item_model_prototypes", itemModelFacts),
        FactCategory("block_default_properties", blockDefaults),
        FactCategory("block_model_seeds", blockModelSeeds),
        FactCategory("block_tints", blockTints),
        FactCategory("block_fluid_states", blockFluids),
        FactCategory("air_flags", airBlocks),
        FactCategory("block_entity_renderer_registrations", blockEntityRenderers),
        FactCategory("special_item_models", specialItemModels),
        FactCategory("spawn_egg_relationships", spawnEggs),
        FactCategory("block_item_relationships", blockItems),
        FactCategory("equipment_attachments", equipmentFacts),
        FactCategory("profession_trade_sets", tradingFacts),
        FactCategory("natural_spawn_defaults", mobSpawnFacts),
        FactCategory("statistic_units", statisticUnits),
        FactCategory("potion_color_defaults", potionColors),
        FactCategory("health_defaults", healthDefaults),
        FactCategory("light_storage_defaults", lightStorage),
        FactCategory("map_colors", mapColors),
        FactCategory("legacy_content_ids", legacyContentIDs),
        FactCategory("non_block_definitions", nonBlockDefinitions),
        FactCategory("portal_rules", portalFacts),
        FactCategory("save_identifier_renames", saveRenames),
        FactCategory("saved_text_formats", savedText),
        FactCategory("legacy_chunk_formats", legacyChunkFacts),
    ]
}

package var factCategoryNames: [String] { FactCategory.all.map(\.name) }

/// Every generated file, with the library's cache identities last.
package func generatedFiles(from extraction: Extraction) throws -> [SourceFile] {
    let files = try FactCategory.all.flatMap { try $0.files(extraction) }
    let texts = Dictionary(uniqueKeysWithValues: files.map { ($0.path, $0.text) })
    var shipped = [LibraryFile: String]()
    for file in LibraryFile.allCases { shipped[file] = texts[file.path] }
    return files + [try interpretationDigestFile(shipped)]
}
