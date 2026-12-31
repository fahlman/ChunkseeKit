import ToolSupport

// What older saves meant, from the game's own upgrade code.

func legacyContentIDs(_ extraction: Extraction) throws -> [SourceFile] {
    let facts = try extraction.facts["legacyContentIDs"]
    let effects = try facts["effects"].object.byNumber, patterns = try facts["patterns"].object.sorted
    guard let first = effects.first?.number, let last = effects.last?.number, first >= 0, last <= Int(UInt16.max),
          !patterns.isEmpty else { throw ToolError("Missing or invalid old effect or banner IDs") }
    let names = Dictionary(uniqueKeysWithValues: effects.map { ($0.number, $0.value) })
    var file = SourceFile(.legacyContentIDs)
    file.add("// MobEffectIdFix.ID_MAP and BannerPatternFormatFix.PATTERN_ID_MAP.")
    file.add("enum GeneratedLegacyContentIDs {")
    file.addTable("effects", "[String?]", try (0...last).map { try names[$0].map { try identifier($0) } ?? "nil" })
    file.addTable("bannerPatterns", "[String: String]", try patterns.map { "\(literal($0.name)): \(try identifier($0.value))" })
    file.add("}")

    var proofs = SourceFile(proofs: "GeneratedLegacyContentProofs")
    proofs.add("""
    // Full native-NBT PLAYER/BLOCK_ENTITY upgrades through the game's current fixers.
    import ChunkseeKit

    enum GeneratedLegacyContentProofs {
    """)
    proofs.addTable("effects", "[(tag: NBT, id: String?)]", try facts["effectProofs"].array.map { proof in
        // The extractor writes the tag as Swift.
        "(\(try proof["tag"].string), \(try proof.optional("id").map { try identifier($0) } ?? "nil"))"
    })
    proofs.addTable("patterns", "[(before: String, id: String)]", try facts["patternProofs"].array.map { proof in
        "(\(literal(try proof["before"].string)), \(literal(try proof["id"].string)))"
    })
    proofs.add("}")
    return [file, proofs]
}

// MARK: - Renames

func saveRenames(_ extraction: Extraction) throws -> [SourceFile] {
    let facts = try extraction.facts["saveRenames"]
    return [try saveRenameTables(facts), try saveRenameProofs(facts)]
}

/// The steps' versions, which can repeat but never go back. The first can be -1, no lower.
private func orderedVersions(of steps: [JSON]) throws -> [Int] {
    let versions = try steps.map { try $0["version"].int }
    guard zip([-1] + versions, versions).allSatisfy({ $0 <= $1 }) else { throw ToolError("Save renames are out of order") }
    return versions
}

func saveRenameTables(_ facts: JSON) throws -> SourceFile {
    let steps = try facts["steps"].array, attributeSteps = try facts["attributeSteps"].array
    let versions = try orderedVersions(of: steps), attributeVersions = try orderedVersions(of: attributeSteps)
    guard !steps.isEmpty, let last = (versions + attributeVersions).max() else { throw ToolError("No save renames") }
    func source(_ step: JSON) throws -> String { "// \(try step["source"].string): \(try step["name"].string)." }

    var file = SourceFile(.saveRenames)
    file.add("// DataFixers' actual rename instances, in application order. Not an ID catalog.")
    file.add("enum GeneratedSaveRenames {")
    file.add("    static let lastVersion = \(last)")
    file.add("    static let steps: [SaveDataUpgrade.Rename] = [")
    let kinds = ["block", "item", "biome", "entity", "blockEntity", "enchantment", "recipe", "advancement", "stat"]
    for (step, version) in zip(steps, versions) {
        let kind = try step["kind"].string
        guard kinds.contains(kind) else { throw ToolError("Unknown kind of save rename: \(kind)") }
        file.add("        \(try source(step))")
        file.add("        .init(kind: .\(kind), version: \(version), changes: [")
        for (old, new) in try step["changes"].object.sorted {
            // Saves could hold an advancement's name without its namespace.
            let isAdvancementPath = kind == "advancement" && old.wholeMatch(of: /:?[a-z0-9_.\/-]+/) != nil
            guard try old != new.string else { throw ToolError("\(old) is renamed to itself") }
            let oldName = try isAdvancementPath ? literal(old) : identifier(old)
            file.add("            \(oldName): \(try identifier(new)),")
        }
        file.add("        ]),")
    }
    file.add("    ]")
    file.add("    static let attributeSteps: [SaveDataUpgrade.AttributeRename] = [")
    for (step, version) in zip(attributeSteps, attributeVersions) {
        let prefixes = list(try step["prefixes"].array.map {
            ".init(from: \(literal(try $0["from"].string)), to: \(literal(try $0["to"].string)))"
        })
        file.add("        \(try source(step))")
        file.add("        .init(version: \(version), changes: \(try textMap(step["changes"])), prefixes: \(prefixes)),")
    }
    file.add("    ]")
    for (kind, introductions) in try facts["entityIntroductions"].object.sorted {
        file.add("    // First input schema accepting each renamed \(kind) ID; not a membership catalog.")
        file.addTable("\(kind)Introductions", "[String: Int]", try introductions.object.sorted.map {
            "\(try identifier($0.name)): \(try $0.value.int)"
        })
    }

    let numbers = try facts["numericItems"]
    file.add("    // \(try numbers["source"].string). Historical numeric item codec, not current membership.")
    file.add("    static let numericItemBoundary = \(try numbers["boundary"].int)")
    file.add("    static let numericItemFallback = \(literal(try numbers["fallback"].string))")
    file.addTable("numericItems", "[Int32: String]", try numbers["mappings"].object.byNumber.map { number, name in
        guard Int32(exactly: number) != nil else { throw ToolError("Not a saved item number: \(number)") }
        return "\(number): \(try identifier(name))"
    })

    let names = try facts["itemNames"]
    file.add("    // \(try names["source"].string). Saved string identity and variant, not numeric item IDs.")
    file.add("    static let itemNameBoundary = \(try names["boundary"].int)")
    file.addTable("itemNames", "[String: [Int: String]]", try names["mappings"].object.sorted.map { name, variants in
        "\(literal(name)): \(dictionary(try variants.object.byNumber.map { (String($0.number), literal(try $0.value.string)) }))"
    })
    file.addTable("itemDamageChanges", "[SaveDataUpgrade.DamageChange]", try facts["itemDamageChanges"].array.map { change in
        let damages = dictionary(try change["changes"].object.byNumber.map { (String($0.number), String(try $0.value.int)) })
        return row("\(try change["source"].string).", ".init(id: \(literal(try change["id"].string)), "
                   + "version: \(try change["version"].int), changes: \(damages))")
    })
    file.add("}")
    return file
}

private func saveRenameProofs(_ facts: JSON) throws -> SourceFile {
    /// Entities are checked at many versions with the same result, so those share an entry.
    struct EntityCase: Hashable {
        let kind: String, input: String, expected: String

        static func precedes(_ first: EntityCase, _ second: EntityCase) -> Bool {
            if first.kind != second.kind { return inCodeOrder(first.kind, second.kind) }
            if first.input != second.input { return inCodeOrder(first.input, second.input) }
            return inCodeOrder(first.expected, second.expected)
        }
    }

    var samples = [String](), entities = [EntityCase: Set<Int>]()
    for proof in try facts["proofs"].array {
        let kind = try proof["kind"].string, version = try proof["version"].int
        let input = try proof["input"].string, expected = try proof["expected"].string
        if ["entity", "blockEntity"].contains(kind) {
            entities[EntityCase(kind: kind, input: input, expected: expected), default: []].insert(version)
        } else {
            samples.append(".init(kind: \(literal(kind)), version: \(version), input: \(literal(input)), "
                           + "expected: \(literal(expected)))")
        }
    }

    var file = SourceFile(proofs: "GeneratedSaveRenameProofs")
    file.add("// Expected names returned by Minecraft's full DataFixers.update chain.")
    file.add("enum GeneratedSaveRenameProofs {")
    file.add("    struct Sample: Sendable { let kind: String; let version: Int; let input: String; let expected: String }")
    file.addTable("samples", "[Sample]", samples)
    file.add("    struct EntitySample: Sendable { let kind: String; let input: String; let expected: String; let versions: [Int] }")
    file.add("    static let entitySamples: [EntitySample] = [")
    for (entity, versions) in entities.sorted(by: { EntityCase.precedes($0.key, $1.key) }) {
        file.add("        .init(kind: \(literal(entity.kind)), input: \(literal(entity.input)), "
                 + "expected: \(literal(entity.expected)), versions: [")
        let words = versions.sorted().map { "\($0)," }
        for line in wrapped(words.dropLast() + [String(words.last!.dropLast())]) { file.add("            \(line)") }
        file.add("        ]),")
    }
    file.add("    ]")
    file.add("    struct Record: Sendable { let kind: String; let version: Int; let input: String; let output: String }")
    file.addTable("records", "[Record]", try facts["records"].array.map { record in
        ".init(kind: \(literal(try record["kind"].string)), version: \(try record["version"].int), "
            + "input: \(literal(try record["input"].text())), output: \(literal(try record["output"].text())))"
    })
    file.add("    struct LegacyItem: Sendable { let version: Int; let input: String; let damage: Int; let expected: String }")
    file.addTable("legacyItems", "[LegacyItem]", try facts["itemNames"]["proofs"].array.map { proof in
        ".init(version: \(try proof["version"].int), input: \(literal(try proof["input"].string)), "
            + "damage: \(try proof["damage"].int), expected: \(literal(try proof["expected"].string)))"
    })
    file.add("    // Actual ITEM_STACK IDs at the numeric codec boundary; later field conversions are separate.")
    file.add("    struct NumericItem: Sendable { let version: Int; let input: Int32; let expected: String? }")
    file.addTable("numericItems", "[NumericItem]", try facts["numericItems"]["proofs"].array.map { proof in
        // From the boundary on, the game leaves a saved number alone, and it names no item.
        let expected = if case .string(let name) = try proof["expected"] { literal(name) } else { "nil" }
        return ".init(version: \(try proof["version"].int), input: \(try proof["input"].int), expected: \(expected))"
    })
    file.add("}")
    return file
}

private func textMap(_ value: JSON) throws -> String {
    dictionary(try value.object.sorted.map { (literal($0.name), literal(try $0.value.string)) })
}

// MARK: - Text

func savedText(_ extraction: Extraction) throws -> [SourceFile] {
    let facts = try extraction.facts["savedText"]
    let boundary = try facts["boundary"].int, defaultVersion = try facts["savedDataDefaultVersion"].int
    guard boundary > 0, defaultVersion >= 0 else { throw ToolError("Saved text has an invalid version") }
    var file = SourceFile(.savedText)
    file.add("// \(try facts["source"].string). Applied only to declared saved text fields.")
    file.add("enum GeneratedSavedText {")
    file.add("    static let boundary = \(boundary)")
    file.add("    // SavedDataStorage.readTagFromDisk's NbtUtils.getDataVersion fallback.")
    file.add("    static let savedDataDefaultVersion = \(defaultVersion)")
    let kinds = ["entityName", "blockEntityName", "itemName", "lore", "sign", "book", "mapBannerFields"]
    for (kind, encoding) in try facts["encodings"].object.sorted {
        let end = try encoding["boundary"].int
        guard kinds.contains(kind), 0 < end, end < boundary else { throw ToolError("Unknown saved text: \(kind) before \(end)") }
        file.add("    // \(try encoding["source"].string).")
        file.add("    static let \(kind)Boundary = \(end)")
    }
    for (name, source) in [("jsonEntityNames", "EntityCustomNameToComponentFix.fixCustomName"),
                           ("plainBlockEntityNames", "BlockEntityCustomNameToComponentFix.NAMEABLE_BLOCK_ENTITIES")] {
        let names = try facts[name].array.map { try $0.string }.sorted(by: inCodeOrder)
        guard !names.isEmpty else { throw ToolError("\(name) is empty") }
        file.add("    // \(source); historical encoding only, never membership.")
        file.add("    static let \(name): Set<String> = \(list(try names.map { try identifier($0) }))")
    }
    file.add("    // WrittenBookPagesStrictJsonFix's item predicate.")
    file.add("    static let writtenBookID = \(literal(try facts["writtenBookID"].string))")
    file.add("}")

    var proofs = SourceFile(proofs: "GeneratedSavedTextProofs")
    proofs.add("""
    // Native NBT written by Minecraft after its actual data-fixer calls.
    enum GeneratedSavedTextProofs {
        struct Sample: Sendable {
            let kind: String; let version: Int; let targetVersion: Int
            let input: String; let output: String?; let error: String?
        }
    """)
    proofs.addTable("samples", "[Sample]", try facts["proofs"].array.map { proof in
        let output = try proof.optional("output"), error = try proof.optional("error")
        guard (output == nil) != (error == nil) else { throw ToolError("A saved-text check needs either output or an error") }
        return ".init(kind: \(literal(try proof["kind"].string)), version: \(try proof["version"].int), "
            + "targetVersion: \(try proof["targetVersion"].int), input: \(literal(try proof["input"].string)), "
            + "output: \(try optionalText(output)), error: \(try optionalText(error)))"
    })
    proofs.add("}")
    return [file, proofs]
}

private func optionalText(_ value: JSON?) throws -> String {
    try value.map { literal(try $0.string) } ?? "nil"
}

// MARK: - Chunks

func legacyChunkFacts(_ extraction: Extraction) throws -> [SourceFile] {
    let facts = try extraction.facts["legacyChunks"]
    guard let lightReset = try facts["lightResets"].array.map({ try $0.int }).max() else { throw ToolError("No light resets") }
    var file = SourceFile(.legacyChunkFacts)
    file.add("// ChunkHeightAndBiomeFix and the preceding format fixers; not a biome catalog.")
    file.add("enum GeneratedLegacyChunkFacts {")
    for (name, fix) in [("heightmapNameBoundary", "HeightmapRenamingFix"), ("sectionBoundary", "ChunkHeightAndBiomeFix")] {
        file.add("    static let \(name) = \(try facts["boundaries"][fix].int)")
    }
    file.add("    // Repeated ChunkDeleteLightFix instances; any later reset invalidates saved light.")
    file.add("    static let lightResetBoundary = \(lightReset)")
    for (name, comment) in [
        ("finishedBelowZeroTargets", "How ChunkHeightAndBiomeFix and RemapChunkStatusFix record that an Overworld chunk was full."),
        ("statusesWithoutBlockBiomes", "MoveNoiseBiomesFix.STATUSES_WITHOUT_BIOMES."),
    ] {
        let statuses = try facts[name].array.map(identifier)
        guard !statuses.isEmpty else { throw ToolError("No chunk statuses for \(name)") }
        file.add("    // \(comment)")
        file.add("    static let \(name): Set<String> = \(list(statuses))")
    }
    for (name, constant) in [("oldSectionCount", "OLD_SECTION_COUNT"), ("newSectionCount", "NEW_SECTION_COUNT"),
                             ("newMinSectionY", "NEW_MIN_SECTION_Y"), ("heightmapBits", "HEIGHTMAP_BITS"),
                             ("biomeContainerSize", "BIOME_CONTAINER_SIZE")] {
        file.add("    static let \(name) = \(try facts["geometry"][constant].int)")
    }
    for name in ["emptyBlock", "defaultBiome"] {
        file.add("    static let \(name) = \(try identifier(facts[name]))")
    }
    file.add("    // ChunkHeightAndBiomeFix.BIOMES_BY_ID; only numeric save-code meanings.")
    file.addTable("biomes", "[Int: String]", try facts["biomes"].object.byNumber.map { "\($0.number): \(try identifier($0.value))" })
    file.addTable("statusSteps", "[SaveDataUpgrade.ChunkStatusRename]", try facts["statusSteps"].array.map { step in
        row("\(try step["source"].string).", ".init(version: \(try step["version"].int), aliases: \(try textMap(step["aliases"])), "
            + "fallback: \(try optionalText(step.optional("fallback"))))")
    })
    file.add("    // HeightmapRenamingFix.fix; a name can split into several maps.")
    file.addTable("heightmapNames", "[String: [String]]", try facts["heightmapNames"].object.sorted.map { name, targets in
        "\(literal(name)): \(list(try targets.array.map { literal(try $0.string) }))"
    })
    file.add("}")

    var proofs = SourceFile(proofs: "GeneratedLegacyChunkProofs")
    proofs.add("// Whole synthetic chunks passed through Minecraft's complete CHUNK fix chain.")
    proofs.add("enum GeneratedLegacyChunkProofs {")
    proofs.add("    struct Record: Sendable { let name: String; let version: Int; let input: String; let output: String }")
    func proof(_ record: JSON) throws -> String {
        ".init(name: \(literal(try record["name"].string)), version: \(try record["version"].int), "
            + "input: \(literal(try record["input"].text())), output: \(literal(try record["output"].text())))"
    }
    proofs.addTable("records", "[Record]", try facts["records"].array.map(proof))
    proofs.add("    // Overworld chunks upgraded without being loaded; each output's DataVersion is the version that wrote it.")
    proofs.addTable("unloaded", "[Record]", try facts["unloadedRecords"].array.map(proof))
    proofs.add("}")
    return [file, proofs]
}
