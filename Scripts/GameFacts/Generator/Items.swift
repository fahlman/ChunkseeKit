import ToolSupport

func enchantmentEffects(_ extraction: Extraction) throws -> [SourceFile] {
    let facts = try extraction.facts["enchantmentEffects"]
    var file = SourceFile(.enchantmentEffects)
    file.add("enum GeneratedEnchantmentEffects {")
    file.add("    enum Component: Sendable { case attributes, conditionalEffects, conditionalValues, value, sounds, "
             + "sound, soundList, unit }")
    file.add("    enum Effect: Sendable { case attribute, allOf, noAttribute, unavailable }")
    for (name, type) in [("components", "Component"), ("effects", "Effect")] {
        file.add("")
        file.addTable(name, "[String: \(type)]", try facts[name].object.sorted.map { id, entry in
            let format = try entry["format"].string
            guard format.wholeMatch(of: /[a-zA-Z]+/) != nil else { throw ToolError("Not an effect format: \(format)") }
            return row(try entry["source"].string, "\(literal(id)): .\(format)")
        })
    }
    file.add("}")
    return [file]
}

func itemModelFacts(_ extraction: Extraction) throws -> [SourceFile] {
    let facts = try extraction.facts["itemModels"]
    let charges = try facts["chargeNames"].object
    guard Set(charges.names) == ["NONE", "ARROW", "ROCKET"] else {
        throw ToolError("The game has a new crossbow charge. Read its code before adding it.")
    }
    var file = SourceFile(.itemModelFacts)
    file.add("// Sources: BuiltInRegistries.ITEM, Item.components, DataComponents.BLOCK_STATE/CHARGED_PROJECTILES.")
    file.add("""
    enum GeneratedItemModelFacts {
        struct Prototype: Sendable {
            let components: Set<String>
            let blockState: [String: String]
            let charge: String
        }

        // Charge.get uses Items.FIREWORK_ROCKET; names come from CrossbowItem.ChargeType.getSerializedName.
    """)
    file.add("    static let rocketItem = \(literal(try facts["rocketItem"].string))")
    for name in charges.names {
        file.add("    static let \(name.lowercased())Charge = \(literal(try charges[name]!.string))")
    }
    file.add("")
    let prototypes = try identifiersByValue(facts["prototypes"].object.sorted).map { prototype, names in
        let components = list(try prototype["components"].array.map { literal(try $0.string) })
        let state = dictionary(try prototype["blockState"].object.sorted.map { (literal($0.name), literal(try $0.value.string)) })
        return SharedValue(
            comments: ["Item.components for these registered items; value details stay in the game/save."], names: names,
            value: ".init(components: \(components), blockState: \(state), charge: \(literal(try prototype["charge"].string)))")
    }
    file.addSharedValues("prototypes", "Prototype", called: "prototype", prototypes)
    file.add("}")
    return [file]
}

func spawnEggs(_ extraction: Extraction) throws -> [SourceFile] {
    var file = SourceFile(.spawnEggs)
    file.add("enum GeneratedSpawnEggs {")
    file.addTable("items", "[String: String]", try extraction.facts["spawnEggs"].object.sorted.map { mob, item in
        row("SpawnEggItem among item-registry ENTITY_DATA / TypedEntityData.type matches.",
            "\(try identifier(mob)): \(try identifier(item))")
    })
    file.add("}")
    return [file]
}

func equipmentFacts(_ extraction: Extraction) throws -> [SourceFile] {
    let facts = try extraction.facts["equipment"]
    let count = try facts["legacySaddleCount"].int
    guard 1...Int(Int32.max) ~= count else { throw ToolError("Not a saddle count: \(count)") }
    var file = SourceFile(.equipmentFacts)
    file.add("enum GeneratedEquipmentFacts {")
    file.add("    // SaddleEquipmentSlotFix.fixEntityWithSaddleFlag supplies the entire old flag's item.")
    file.add("    static let legacySaddleItem = \(try identifier(facts["legacySaddleItem"]))")
    file.add("    static let legacySaddleCount = \(count)")
    file.add("    // AbstractChestedHorse.mobInteract tests Items.CHEST before setting ChestedHorse.")
    file.add("    static let attachedChestItem = \(try identifier(facts["attachedChestItem"]))")
    file.add("}")
    return [file]
}

func potionColors(_ extraction: Extraction) throws -> [SourceFile] {
    let facts = try extraction.facts["potionColors"]
    let colors = try facts["effects"].object

    func effect(_ value: JSON, isProof: Bool = false) throws -> String {
        let id = try value["id"].string, amplifier = try value["amplifier"].int
        guard colors[id] != nil, 0...255 ~= amplifier else { throw ToolError("Unknown potion ingredient: \(id) \(amplifier)") }
        let visibility = isProof ? ", visible: \(try value["visible"].bool)" : ""
        return ".init(id: \(try identifier(id)), amplifier: \(amplifier)\(visibility))"
    }

    var file = SourceFile(.potionColors)
    file.add("// BuiltInRegistries.MOB_EFFECT -> MobEffect.getColor.")
    file.add("enum GeneratedPotionColors {")
    file.addTable("effects", "[String: UInt32]", try colors.sorted.map { "\(try identifier($0.name)): \(try rgb($0.value))" })
    file.add("    // Potion.getEffects: visible color ingredients and their actual amplifiers.")
    file.addTable("recipes", "[String: [PotionColorEffect]]", try facts["recipes"].object.sorted.map { potion, effects in
        let effects = try effects.array
        guard effects.count <= 4096 else { throw ToolError("\(potion) has more effects than the reader allows") }
        return "\(try identifier(potion)): \(list(try effects.map { try effect($0) }))"
    })
    file.add("}")

    var proofs = SourceFile(proofs: "GeneratedPotionColorProofs")
    proofs.add("// Independent PotionContents.getColorOr outputs, including base/custom mixtures and visibility.")
    proofs.add("enum GeneratedPotionColorProofs {")
    proofs.add("    struct Effect: Sendable { let id: String; let amplifier: Int; let visible: Bool }")
    proofs.add("    struct Case: Sendable { let potion: String?; let effects: [Effect]; let color: UInt32 }")
    proofs.add("    static let defaultColor: UInt32 = \(try rgb(facts["proofDefaultColor"]))")
    proofs.addTable("cases", "[Case]", try facts["proofs"].array.map { proof in
        let potion = try proof.optional("potion").map { try identifier($0) } ?? "nil"
        let effects = list(try proof["effects"].array.map { try effect($0, isProof: true) })
        return ".init(potion: \(potion), effects: \(effects), color: \(try rgb(proof["color"])))"
    })
    proofs.add("}")
    return [file, proofs]
}
