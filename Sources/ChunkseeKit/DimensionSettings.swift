import Foundation

/// Independently available facts from one dimension definition, saved or from a data pack.
public struct DimensionSettings: Sendable, Equatable {
    public let type: DimensionType?
    /// Nil for non-noise generators or missing, unreadable or unresolved generation bounds.
    /// Other facts, such as sea level, can be independently unavailable.
    public let noiseGeneration: NoiseGenerationSettings?
}

/// One dimension's links to its type and noise settings, or the values themselves.
private struct DimensionDefinition {
    enum Value { case reference(String), saved(NBT), resource([String: Any]) }
    let type: Value?
    /// Nil for a generator other than minecraft:noise, which has none of these settings.
    let noise: Value?

    init?(_ nbt: NBT) {
        guard nbt.compound != nil else { return nil }
        func value(_ field: NBT?) -> Value? { field.map { $0.string.map(Value.reference) ?? .saved($0) } }
        type = value(nbt["type"])
        noise = Self.isNoise(nbt["generator"]?["type"]?.string) ? value(nbt["generator"]?["settings"]) : nil
    }

    init?(json: Data) {
        guard json.count <= ZipResources.maximumResourceSize,
              let fields = try? AssetJSON.object(from: json) else { return nil }
        func value(_ field: Any?) -> Value? {
            (field as? String).map(Value.reference) ?? (field as? [String: Any]).map(Value.resource)
        }
        type = value(fields["type"])
        let generator = fields["generator"] as? [String: Any]
        noise = Self.isNoise(generator?["type"] as? String) ? value(generator?["settings"]) : nil
    }

    private static func isNoise(_ generator: String?) -> Bool {
        generator.flatMap(Identifier.init)?.description == "minecraft:noise"
    }
}

extension World {
    /// Resolves each dimension's link to its type, not dimension folder names or occupied sections.
    ///
    /// Reads modern world_gen_settings or legacy WorldGenSettings, including inline definitions, and
    /// the dimensions that enabled data packs define. As in the game, a pack's definition replaces a
    /// saved one with the same ID.
    /// References resolve through enabled folder/ZIP data packs, in priority order.
    /// Pass nil explicitly when no game is available; missing definitions remain unavailable.
    /// Built-in packs, overlays and resource filters
    /// are unsupported: an unresolved higher-priority pack prevents falling back to lower ones.
    /// Missing/malformed/unresolved types are omitted. Read errors propagate. No files are written.
    /// Folder references use registered resources: linked category folders and descendants are
    /// skipped, while contained namespace aliases are allowed.
    /// This type-only query does not load generator resources.
    ///
    /// Uses the caller's supplied jar for vanilla definitions, including time/sky metadata.
    /// Version labels do not gate readable definitions. Enabled folder/ZIP overrides retain
    /// priority; a bad override never falls back to the jar. No jar artwork is read or retained here.
    public func dimensionTypes(assets: GameAssets?) throws -> [String: DimensionType] {
        try dimensionTypes(from: resourcePacks(assets: assets) ?? .unavailable)
    }

    /// For a query that also reads other resources, so that it loads the enabled packs once.
    func dimensionTypes(from stack: WorldResourceStack) throws -> [String: DimensionType] {
        try readDimensionSettings(includeGeneration: false, from: stack).compactMapValues(\.type)
    }

    /// Reads each dimension's type and noise-generation facts together. The two values
    /// resolve independently; an unavailable generator does not discard a known dimension type.
    /// Uses the same pack priority and unsupported-resource rules as dimensionTypes(assets:).
    /// Only minecraft:noise generators have noiseGeneration. No roof or biome is inferred.
    /// Pass nil explicitly when no game is available; missing definitions remain unavailable.
    public func dimensionSettings(assets: GameAssets?) throws -> [String: DimensionSettings] {
        try readDimensionSettings(includeGeneration: true, from: resourcePacks(assets: assets) ?? .unavailable)
    }

    private func readDimensionSettings(includeGeneration: Bool, from stack: WorldResourceStack) throws -> [String: DimensionSettings] {
        try Task.checkCancellation()
        let settings: NBT?
        if let saved = try savedData("world_gen_settings") {
            settings = saved["data"]
        } else {
            settings = level.nbt["WorldGenSettings"]
        }
        // Packs can define dimensions for a world that has no list of its own.
        let saved = settings?["dimensions"]?.compound ?? [:]
        let definitions = try dimensionDefinitions(saved: saved, in: stack)
        func isReference(_ value: DimensionDefinition.Value?) -> Bool {
            if case .reference = value { true } else { false }
        }
        let hasTypes = definitions.values.contains { isReference($0.type) }
        let hasNoise = includeGeneration && definitions.values.contains { isReference($0.noise) }
        let types = try WorldResourcePack.Registry(directory: "dimension_type", in: hasTypes ? stack : .empty)
        let generators = try WorldResourcePack.Registry(directory: "worldgen/noise_settings", in: hasNoise ? stack : .empty)
        return try definitions.mapValues { definition in
            try Task.checkCancellation()
            let type: DimensionType? = switch definition.type {
            case .reference(let id): try types.read(id, json: DimensionType.init(json:))
            case .saved(let nbt): DimensionType(nbt)
            case .resource(let fields): DimensionType(jsonObject: fields)
            case nil: nil
            }
            let noise: NoiseGenerationSettings? = switch includeGeneration ? definition.noise : nil {
            case .reference(let id): try generators.read(id, json: NoiseGenerationSettings.init(json:))
            case .saved(let nbt): NoiseGenerationSettings(nbt)
            case .resource(let fields): NoiseGenerationSettings(jsonObject: fields)
            case nil: nil
            }
            return DimensionSettings(type: type, noiseGeneration: noise)
        }
    }

    /// The game takes every dimension from the enabled packs, then adds the saved ones that no pack
    /// defines (WorldDimensions.bake). A dimension that a pack adds may not be in the save.
    /// An unreadable definition in a pack leaves its dimension out rather than showing the saved one.
    private func dimensionDefinitions(saved: [String: NBT], in stack: WorldResourceStack) throws
        -> [String: DimensionDefinition] {
        let resources = try WorldResourcePack.Registry(directory: "dimension", in: stack)
        var result: [String: DimensionDefinition] = [:]
        var seen = Set<String>(), duplicates = Set<String>()
        for (key, dimension) in saved {
            guard let identifier = Identifier(key), !identifier.path.isEmpty else { continue }
            let id = identifier.description
            if seen.insert(id).inserted { result[id] = DimensionDefinition(dimension) } else { duplicates.insert(id) }
        }
        for id in duplicates { result[id] = nil }
        for id in resources.identifiers { result[id] = try resources.read(id, json: DimensionDefinition.init(json:)) }
        return result
    }
}
