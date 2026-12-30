import ToolSupport

// MARK: - Dyes

struct Dye {
    let id: Int
    let name: String
    let textureRGB: String

    /// `light_blue` becomes `lightBlue`.
    var caseName: String {
        let words = name.split(separator: "_")
        return String(words[0]) + words.dropFirst().map { $0.prefix(1).uppercased() + String($0.dropFirst()) }.joined()
    }

    /// In ID order.
    static func all(in extraction: Extraction) throws -> [Dye] {
        let dyes = try extraction.facts["dyes"].array.map { dye in
            let name = try dye["name"].string
            guard name.wholeMatch(of: /[a-z]+(?:_[a-z]+)*/) != nil else { throw ToolError("Not a dye name: \(name)") }
            return Dye(id: try dye["id"].int, name: name, textureRGB: try rgb(dye["textureRGB"]))
        }.sorted { $0.id < $1.id }
        guard !dyes.isEmpty, Set(dyes.map(\.id)).count == dyes.count, Set(dyes.map(\.name)).count == dyes.count else {
            throw ToolError("Missing or repeated dyes")
        }
        return dyes
    }
}

func dyeColors(_ extraction: Extraction) throws -> [SourceFile] {
    let dyes = try Dye.all(in: extraction)
    var file = SourceFile(.dyeColor)
    file.add("// Source: net.minecraft.world.item.DyeColor getId/getSerializedName; CommonColors.TEXTURE_TINT_COLORS.")
    file.add("/// The game's saved dye identities. Display names stay client-owned.")
    file.add("public enum DyeColor: String, CaseIterable, Sendable, Hashable {")
    for dye in dyes { file.add("    case \(dye.caseName) = \(literal(dye.name))") }
    file.add("")
    file.add("    /// Invalid IDs remain unavailable instead of wrapping to another color.")
    file.add("    public init?(legacyID: Int) {")
    file.add("        switch legacyID {")
    for dye in dyes { file.add("        case \(dye.id): self = .\(dye.caseName)") }
    file.add("        default: return nil")
    file.add("        }")
    file.add("    }")
    file.add("")
    file.add("    /// Extracted texture multiplier, not a presentation palette.")
    file.add("    var textureDiffuseRGB: UInt32 {")
    file.add("        switch self {")
    for dye in dyes { file.add("        case .\(dye.caseName): \(dye.textureRGB)") }
    file.add("        }")
    file.add("    }")
    file.add("}")
    return [file]
}

// MARK: - Saved mob appearance

/// How one class saves its look: a save format, not a list of looks. The numbers' meanings come
/// from the game's own enums, and subclasses save the same way.
private struct AppearanceSchema {
    enum Meanings {
        case code(String), dyes, catTypes, savedText
    }

    let label: String
    let entityClass: String
    let field: String
    let meanings: Meanings

    init(_ label: String, _ entityClass: String, _ field: String, _ meanings: Meanings) {
        self.label = label
        self.entityClass = "net.minecraft.world.entity.animal." + entityClass
        self.field = field
        self.meanings = meanings
    }

    static let all = [
        AppearanceSchema("axolotl", "axolotl.Axolotl", "Variant", .code("axolotl.Axolotl$Variant")),
        AppearanceSchema("parrot", "parrot.Parrot", "Variant", .code("parrot.Parrot$Variant")),
        AppearanceSchema("llama", "equine.Llama", "Variant", .code("equine.Llama$Variant")),
        AppearanceSchema("horse", "equine.Horse", "Variant", .code("equine.Variant")),
        AppearanceSchema("sheep", "sheep.Sheep", "Color", .dyes),
        AppearanceSchema("cat", "feline.Cat", "CatType", .catTypes),
        AppearanceSchema("rabbit", "rabbit.Rabbit", "RabbitType", .code("rabbit.Rabbit$Variant")),
        AppearanceSchema("tropicalFish", "fish.TropicalFish", "Variant", .code("fish.TropicalFish$Pattern")),
        AppearanceSchema("fox", "fox.Fox", "Type", .savedText),
        AppearanceSchema("mooshroom", "cow.MushroomCow", "Type", .savedText),
    ]

    /// The numbers' meanings as Swift, and where they come from.
    func variants(in extraction: Extraction) throws -> (values: String, source: String) {
        switch meanings {
        case .code(let name):
            let source = "net.minecraft.world.entity.animal." + name
            return (try numbered(extraction.facts["variants"][source].object.byNumber), source)
        case .dyes:
            let dyes = try Dye.all(in: extraction).map { (number: $0.id, value: JSON.string($0.name)) }
            return (try numbered(dyes), "net.minecraft.world.item.DyeColor")
        case .catTypes:
            return (try numbered(extraction.facts["legacyCatTypes"].object.byNumber, prefix: ""),
                    "EntityVariantFix(CatType), then DataFixers through the current release")
        case .savedText:
            return ("[:]", "saved string, retained as-is")
        }
    }
}

private func numbered(_ entries: [(number: Int, value: JSON)], prefix: String = "minecraft:") throws -> String {
    guard !entries.isEmpty else { throw ToolError("An appearance table is empty") }
    return dictionary(try entries.map { number, value in
        let name = try value.string
        guard name.wholeMatch(of: /[a-z0-9_.:\/-]+/) != nil else { throw ToolError("Not an appearance name: \(name)") }
        return (String(number), literal(prefix + name))
    })
}

func mobAppearance(_ extraction: Extraction) throws -> [SourceFile] {
    let facts = extraction.facts
    var file = SourceFile(.mobAppearance)
    file.add("""
    enum GeneratedMobAppearance {
        struct Schema: Sendable {
            let field: String
            var variants: [Int: String] = [:]
            var markings: [Int: String]? = nil
            var bodyShapes: [Int: String]? = nil
        }

    """)
    for schema in AppearanceSchema.all {
        let (values, source) = try schema.variants(in: extraction)
        file.add("    // \(schema.entityClass).\(schema.field); values: \(source).")
        var extra = ""
        if schema.label == "horse" {
            file.add("    // Markings.getId/code symbols; NONE is represented by absent markings.")
            let markings = try facts["variants"]["net.minecraft.world.entity.animal.equine.Markings"].object.byNumber
            extra = ", markings: " + (try numbered(markings.filter { $0.value != .string("none") }))
        }
        if schema.label == "tropicalFish" {
            extra = ", bodyShapes: " + (try numbered(facts["fishBodyShapes"].object.byNumber, prefix: ""))
        }
        file.add("    private static let \(schema.label) = "
                 + "Schema(field: \(literal(schema.field)), variants: \(values)\(extra))")
    }
    var found = Set<String>()
    file.add("")
    file.add("    static let schemas: [String: Schema] = [")
    for (name, entity) in extraction.entities.sorted {
        let ancestry = Set(try entity["ancestry"].array.map { try $0.string })
        let schemas = AppearanceSchema.all.filter { ancestry.contains($0.entityClass) }
        guard schemas.count <= 1 else { throw ToolError("\(name) matches more than one appearance format") }
        guard let schema = schemas.first else { continue }
        found.insert(schema.label)
        file.add("        \(try identifier(name)): \(schema.label), // \(try entity["class"].string)")
    }
    guard found.count == AppearanceSchema.all.count else { throw ToolError("An appearance class has no registered mob") }
    file.add("    ]")
    file.add("")
    file.add("    // TropicalFish.Base.id/code symbols supply bodyShapes; Pattern.getPackedId includes the size byte.")
    file.add("    // Panda.Gene.getSerializedName/isRecessive and NORMAL supply dominance and the normal look.")
    file.addTable("pandaRecessiveGenes", "[String: Bool]",
                  try facts["pandaRecessiveGenes"].object.sorted.map { "\(literal($0.name)): \(try $0.value.bool)" })
    file.add("    static let pandaNormalVariant = \(literal(try facts["pandaNormalVariant"].string))")
    file.add("}")
    return [file]
}

// MARK: - Drawn colors and default looks

func creatureColors(_ extraction: Extraction) throws -> [SourceFile] {
    func source(_ kind: String, _ value: JSON) throws -> String {
        switch kind {
        case "tint": ".tint(\(try rgb(value)))"
        case "texture": ".texture(\(try identifier(value)))"
        default: throw ToolError("Unknown creature color source: \(kind)")
        }
    }

    var file = SourceFile(.creatureColors)
    file.add("// Sources: SheepRenderState.getWoolColor/ColorLerper.Type.SHEEP and AxolotlRenderer.TEXTURE_BY_TYPE.")
    file.add("enum GeneratedCreatureColors {")
    var sources = [String](), cases = [String]()
    for (index, entry) in try extraction.facts["creatureColors"].array.enumerated() {
        let entityClass = try entry["entityClass"].string, kind = try entry["kind"].string
        let values = try entry["values"].object, proofs = try entry["proofs"].object
        guard !values.isEmpty, Set(values.names) == Set(proofs.names) else {
            throw ToolError("\(entityClass) has colors without expected results")
        }
        let members = try extraction.entities.sorted.filter {
            try $0.value["ancestry"].array.contains(.string(entityClass))
        }.map { try identifier($0.name) }
        guard !members.isEmpty else { throw ToolError("\(entityClass) has no registered mob") }
        file.add("    // \(entityClass)")
        file.addTable("values\(index)", "[String: CreatureAppearance.ColorSource]", isPrivate: true,
                      try values.sorted.map { "\(try identifier($0.name)): \(try source(kind, $0.value))" })
        file.add("")
        for member in members {
            sources.append("\(member): values\(index)")
            for (variant, expected) in proofs.sorted {
                cases.append("Case(species: \(member), variant: \(try identifier(variant)), "
                             + "expected: \(try source(kind, expected)))")
            }
        }
    }
    file.addTable("sources", "[String: [String: CreatureAppearance.ColorSource]]", sources)
    file.add("}")

    var proofs = SourceFile(proofs: "GeneratedCreatureColorProofs")
    proofs.add("""
    import ChunkseeKit

    enum GeneratedCreatureColorProofs {
        struct Case: Sendable {
            let species: String
            let variant: String
            let expected: CreatureAppearance.ColorSource
        }

        // Results from the game's render-state and texture-selection methods.
    """)
    proofs.addTable("cases", "[Case]", cases)
    proofs.add("}")
    return [file, proofs]
}
