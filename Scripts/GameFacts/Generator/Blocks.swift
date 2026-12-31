import ToolSupport

func blockDefaults(_ extraction: Extraction) throws -> [SourceFile] {
    let blocks = try extraction.facts["blockDefaults"].object
    guard !blocks.isEmpty else { throw ToolError("No registered blocks") }
    // Also the names of blocks that get no entry below.
    for name in blocks.names { _ = try identifier(name) }
    // The reader already treats a block without an entry as having no default properties.
    let properties = try blocks.sorted.map { (name: $0.name, value: try $0.value["properties"]) }
        .filter { try !$0.value.object.isEmpty }
    var file = SourceFile(.blockDefaults)
    file.add("// Actual code defaults, not a block inventory or a property-domain validator.")
    file.add("enum GeneratedBlockDefaults {")
    let defaults = try identifiersByValue(properties).map { value, names in
        SharedValue(
            comments: ["BuiltInRegistries.BLOCK -> Block.defaultBlockState -> BlockState.getValue / Property.getName."],
            names: names,
            value: dictionary(try value.object.sorted.map { (try propertyName($0.name), try propertyValue($0.value.string)) }))
    }
    file.addSharedValues("values", "[String: String]", called: "properties", defaults)
    file.add("}")
    return [file]
}

func blockModelSeeds(_ extraction: Extraction) throws -> [SourceFile] {
    func offset(_ value: JSON) throws -> String {
        let numbers = try value.array.map { number in
            guard let number = Int32(exactly: try number.int) else { throw ToolError("A seed offset is too large") }
            return String(number)
        }
        guard numbers.count == 3 else { throw ToolError("A seed offset needs three numbers") }
        return "SIMD3<Int32>(\(numbers.joined(separator: ", ")))"
    }

    let facts = try extraction.facts["blockModelSeeds"]
    // Only the format and the method that decides it; the entry also counts the states checked.
    let formats = try facts["blocks"].object.sorted.map { name, block in
        (name: name, value: JSON.array([try block["format"], try block["seedMethod"]]))
    }
    var file = SourceFile(.blockModelSeeds)
    file.add("// Code-only seed behavior, not a block-existence catalog.")
    file.add("// Sources: \(try facts["sources"].array.map { try $0.string }.joined(separator: ", ")).")
    file.add("enum GeneratedBlockModelSeeds {")
    file.add("    enum Format: Sendable { case ordinary, bed, doubleBlock }")
    file.addSharedValues("formats", "Format", called: "format", try identifiersByValue(formats).map { value, names in
        let format = try value.array[0].string, method = try value.array[1].string
        guard ["ordinary", "bed", "doubleBlock"].contains(format) else { throw ToolError("Unknown seed format: \(format)") }
        return SharedValue(comments: ["\(method); every registered state checked by the extractor."],
                           names: names, value: ".\(format)")
    })
    file.add("    static let ordinaryOffset = \(try offset(facts["ordinaryOffset"]))")
    file.addTable("doubleBlockOffsets", "[String: SIMD3<Int32>]", try facts["doubleBlockOffsets"].object.sorted.map {
        "\(literal($0.name)): \(try offset($0.value))"
    })
    file.addTable("bedOffsets", "[String: [String: SIMD3<Int32>]]", try facts["bedOffsets"].object.sorted.map { part, offsets in
        let rows = try offsets.object.sorted.map { "            \(literal($0.name)): \(try offset($0.value)),\n" }
        return "\(literal(part)): [\n\(rows.joined())        ]"
    })
    file.add("}")
    return [file]
}

func blockTints(_ extraction: Extraction) throws -> [SourceFile] {
    func tint(_ value: JSON) throws -> String {
        let names = Set(try value.object.names)
        if names == ["rgb"] { return ".constant(\(try rgb(value["rgb"])))" }
        if names == ["biome", "yOffset"] {
            let biome = try value["biome"].string, offset = try value["yOffset"].int
            if ["grass", "foliage", "dryFoliage", "water"].contains(biome), Int32(exactly: offset) != nil {
                return ".biome(.\(biome), yOffset: \(offset))"
            }
        }
        throw ToolError("Unknown block tint: \(value.text())")
    }

    func source(_ entry: JSON) throws -> String {
        let properties = try entry["properties"].array.map { try propertyName($0.string) }
        let values = try entry["values"].array
        if properties.isEmpty {
            guard values.count == 1, try values[0]["values"].array.isEmpty else {
                throw ToolError("A constant tint has several values")
            }
            return ".fixed(\(try tint(values[0]["tint"])))"
        }
        let states = try values.map { value in
            let state = try value["values"].array.map { try propertyValue($0.string) }
            guard state.count == properties.count else { throw ToolError("A tint's state has the wrong number of values") }
            return (list(state), try tint(value["tint"]))
        }
        return ".states(properties: \(list(properties)), values: \(dictionary(states)))"
    }

    let facts = try extraction.facts["blockTints"]
    var file = SourceFile(.blockTints)
    file.add("// BlockColors.createDefault / BlockTintSource.colorInWorld; not an existence catalog.")
    file.add("""
    enum GeneratedBlockTints {
        enum Source: Sendable {
            case fixed(BlockTint)
            case states(properties: [String], values: [[String]: BlockTint])
        }
        // ModelBlockRenderer.computeTintColor supplies the missing-index result.
    """)
    file.add("    static let missingSource: BlockTint = \(try tint(facts["missingSource"]))")
    let sources = try identifiersByValue(facts["blocks"].object.sorted).map { value, names in
        let entries = try value.array
        return SharedValue(comments: try entries.map { "\(try $0["source"].string)." }, names: names,
                           value: list(try entries.map(source)))
    }
    file.addSharedValues("sources", "[Source]", called: "sources", sources)
    file.add("}")
    return [file]
}

func blockFluids(_ extraction: Extraction) throws -> [SourceFile] {
    /// A state with no result needs the world around the block, so the reader gets no entry for it.
    func fact(_ entry: JSON, _ result: (JSON) throws -> String, allowsUnknown: Bool) throws -> String {
        let properties = try entry["properties"].array.map { try propertyName($0.string) }
        var states = Set<[String]>()
        var values = [(String, String)]()
        for row in try entry["values"].array {
            let state = try row["values"].array.map { try propertyValue($0.string) }
            guard state.count == properties.count else { throw ToolError("A block state has the wrong number of values") }
            guard states.insert(state).inserted else { throw ToolError("A block state is listed twice") }
            if let value = try row.optional("result") {
                values.append((list(state), try result(value)))
            } else if !allowsUnknown {
                throw ToolError("A block state has no fluid")
            }
        }
        return ".init(properties: \(list(properties)), values: \(dictionary(values)))"
    }

    let blocks = try extraction.facts["blockFluids"]["blocks"].object.sorted
    var file = SourceFile(.blockFluids)
    file.add("// BlockState.getFluidState and isFaceSturdy(UP); not an existence catalog.")
    file.add("enum GeneratedBlockFluids {")
    let fluids = try identifiersByValue(blocks.map { ($0.name, try $0.value["fluid"]) }).map { value, names in
        // The game's empty fluid is an answer too: this state holds none.
        let fluid = try fact(value, { try $0.string.isEmpty ? literal("") : identifier($0) }, allowsUnknown: false)
        return SharedValue(names: names, value: fluid)
    }
    file.addSharedValues("fluids", "BlockStateFact<String>", called: "fact", fluids)
    let faces = try identifiersByValue(blocks.map { ($0.name, try $0.value["solidUpperFace"]) }).map { value, names in
        SharedValue(names: names, value: try fact(value, { String(try $0.bool) }, allowsUnknown: true))
    }
    file.addSharedValues("upperFaces", "BlockStateFact<Bool>", called: "fact", faces)
    file.add("}")
    return [file]
}

func airBlocks(_ extraction: Extraction) throws -> [SourceFile] {
    [try blockFlags(extraction.facts["airBlocks"], .airBlocks, called: "air")]
}

func blockEntityRenderers(_ extraction: Extraction) throws -> [SourceFile] {
    [try blockFlags(extraction.facts["blockEntityRenderers"], .blockEntityRenderers, called: "hasRenderer")]
}

private func blockFlags(_ facts: JSON, _ library: LibraryFile, called parameter: String) throws -> SourceFile {
    var file = SourceFile(library)
    file.add("// \(try facts["source"].string). Not a block-existence catalog.")
    file.add("enum \(library.rawValue) {")
    let flags = try identifiersByValue(facts["flags"].object.sorted).map { value, names in
        SharedValue(names: names, value: String(try value.bool))
    }
    file.addSharedValues("values", "Bool", called: parameter, flags)
    file.add("}")
    return file
}

func blockItems(_ extraction: Extraction) throws -> [SourceFile] {
    let items = try extraction.facts["blockItems"].object
    guard !items.isEmpty else { throw ToolError("No block items") }
    var file = SourceFile(.blockItems)
    file.add("enum GeneratedBlockItems {")
    file.add("    // Each entry is Block.asItem, checked against Item.byBlock after registry bootstrap.")
    file.addTable("items", "[String: String]", try items.sorted.map { "\(try identifier($0.name)): \(try identifier($0.value))" })
    file.add("}")
    return [file]
}

func nonBlockDefinitions(_ extraction: Extraction) throws -> [SourceFile] {
    let names = try extraction.facts["nonBlockDefinitions"].array.map { try $0.string }
    guard Set(names).count == names.count else { throw ToolError("A rendering-only definition is listed twice") }
    var file = SourceFile(.nonBlockDefinitions)
    file.add("enum GeneratedNonBlockDefinitions {")
    file.add("    // BlockStateDefinitions.STATIC_DEFINITIONS, excluding BuiltInRegistries.BLOCK entries.")
    file.add("    static let ids: Set<String> = \(list(try names.sorted(by: inCodeOrder).map { try identifier($0) }))")
    file.add("}")
    return [file]
}
