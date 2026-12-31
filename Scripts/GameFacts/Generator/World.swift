import ToolSupport

func tradingFacts(_ extraction: Extraction) throws -> [SourceFile] {
    let facts = try extraction.facts["trading"]
    let professions = try facts["professions"].object
    let minimum = try facts["minimumLevel"].int, level = try facts["defaultLevel"].int
    guard level >= minimum else { throw ToolError("Villagers start below their lowest level") }
    guard try professions[facts["defaultProfession"].string] != nil else {
        throw ToolError("Villagers start with an unknown profession")
    }
    var file = SourceFile(.tradingFacts)
    file.add("// \(try facts["source"].string). Trade contents are never bundled.")
    file.add("enum GeneratedTradingFacts {")
    file.add("    // VillagerData constructor normalization, checked at signed-int boundaries.")
    file.add("    static let minimumLevel = \(minimum)")
    file.add("    // Villager.createDefaultVillagerData; zombie whole-record fallback has a random profession.")
    file.add("    static let defaultProfession = \(try identifier(facts["defaultProfession"]))")
    file.add("    static let defaultType = \(try identifier(facts["defaultType"]))")
    file.add("    static let defaultLevel = \(level)")
    file.add("    // Inspected entity readers supply whole-record fallbacks, never creature membership.")
    file.add("    enum DataReader: Sendable { case villager, zombieVillager }")
    file.addTable("dataReaders", "[String: DataReader]", try facts["dataReaders"].object.sorted.map { mob, reader in
        let reader = try reader.string
        guard ["villager", "zombieVillager"].contains(reader) else { throw ToolError("Unknown villager reader: \(reader)") }
        return "\(try identifier(mob)): .\(reader)"
    })
    file.addTable("professions", "[String: [Int: String]]", try professions.sorted.map { profession, levels in
        let levels = try levels.object.byNumber.map { (String($0.number), try identifier($0.value)) }
        return "\(try identifier(profession)): \(dictionary(levels))"
    })
    file.add("}")
    return [file]
}

func mobSpawnFacts(_ extraction: Extraction) throws -> [SourceFile] {
    func weight(_ value: JSON) throws -> Int {
        let weight = try value.int
        guard weight >= 0 else { throw ToolError("Not a spawn weight: \(weight)") }
        return weight
    }

    let facts = try extraction.facts["mobSpawns"]
    let defaultWeight = try facts["requiresWeight"].bool ? "nil" : String(weight(facts["defaultWeight"]))
    let candidates = try facts["defaultCandidates"].object.sorted.map { category, entries in
        (literal(category), list(try entries.array.map {
            ".init(entityType: \(try identifier($0["type"])), weight: \(try weight($0["weight"])))"
        }))
    }
    var file = SourceFile(.mobSpawnFacts)
    file.add("enum GeneratedMobSpawnFacts {")
    file.add("    // Weighted.codec(MapCodec): omitted selection weight.")
    file.add("    static let defaultWeight: Int? = \(defaultWeight)")
    file.add("    // EnvironmentAttributes.NATURAL_MOB_SPAWNS.defaultValue -> MobSpawnSettings.")
    file.add("    static let defaultCandidates: [String: [MobSpawnSettings.Candidate]] = \(dictionary(candidates))")
    file.add("}")
    return [file]
}

func statisticUnits(_ extraction: Extraction) throws -> [SourceFile] {
    let facts = try extraction.facts["statisticUnits"]
    var file = SourceFile(.statisticUnits)
    file.add("// Stats registrations -> Stat.formatter -> StatFormatter scale.")
    file.add("enum GeneratedStatisticUnits {")
    file.addTable("values", "[String: PlayerStatistics.Unit]", try facts["units"].object.sorted.map { name, unit in
        let unit = try unit.string
        guard ["centimeters", "ticks", "tenthsOfDamagePoint"].contains(unit) else {
            throw ToolError("Unknown statistic unit: \(unit)")
        }
        return "\(try identifier(name)): .\(unit)"
    })
    file.add("}")

    var proofs = SourceFile(proofs: "GeneratedStatisticUnitProofs")
    proofs.add("// Independent public Stat.format output; no unit labels copied from the table.")
    proofs.add("enum GeneratedStatisticUnitProofs {")
    proofs.addTable("formatted", "[String: [String]]", try facts["formatted"].object.sorted.map { name, values in
        "\(literal(name)): \(list(try ["20", "100", "155"].map { literal(try values[$0].string) }))"
    })
    proofs.add("}")
    return [file, proofs]
}

func healthDefaults(_ extraction: Extraction) throws -> [SourceFile] {
    let facts = try extraction.facts["healthDefaults"]
    let smallest = try facts["minimumCubeSize"].int, largest = try facts["maximumCubeSize"].int
    guard 1 <= smallest, smallest <= largest, largest <= 4096 else {
        throw ToolError("Not a range of cube sizes: \(smallest) to \(largest)")
    }
    let bases = try facts["bases"].object, maximums = try facts["attributeValues"].object
    let player = try facts["player"].string
    guard Set(bases.names) == Set(maximums.names), bases[player] != nil else {
        throw ToolError("Health defaults without expected results")
    }

    var rules = [String: JSON]()
    for rule in try facts["loadingRules"].array {
        guard try rules.updateValue(rule, forKey: rule["class"].string) == nil else {
            throw ToolError("Two health rules for one class")
        }
        switch try rule["kind"].string {
        case "untamedReset": break
        case "cubeSize":
            let count = largest - smallest + 1
            guard try rule["bases"].array.count == count, try rule["actual"].array.count == count else {
                throw ToolError("A cube's health is missing for some sizes")
            }
        case let kind: throw ToolError("Unknown health rule: \(kind)")
        }
    }
    let cubeClasses = try rules.keys.filter { try rules[$0]!["kind"].string == "cubeSize" }.sorted(by: inCodeOrder)

    var cubeKinds = [String](), resets = [String](), defaults = [String](), cubeMaximums = [String]()
    for (name, _) in bases.sorted {
        guard let entity = extraction.entities[name] else { throw ToolError("\(name) has health but isn't registered") }
        let owner = try entity["ancestry"].array.map { try $0.string }.first { rules[$0] != nil }
        let isMob = try entity["mob"].bool, id = literal(name)
        var expected = maximums[name]!
        if let owner, let rule = rules[owner] {
            if let kind = cubeClasses.firstIndex(of: owner) {
                let sizes = try rule["actual"].array
                cubeKinds.append("\(id): \(kind)")
                expected = sizes[0]
                if isMob { cubeMaximums.append("\(id): \(list(try sizes.map(double)))") }
            } else {
                resets.append("\(id): \(try double(rule["base"]))")
                expected = try rule["actual"]
            }
        }
        if isMob { defaults.append("\(id): \(try double(expected))") }
    }

    var file = SourceFile(.healthDefaults)
    file.add("// DefaultAttributes -> AttributeSupplier; bounds from Attributes.MAX_HEALTH.")
    file.add("enum GeneratedHealthDefaults {")
    file.addTable("bases", "[String: Double]", try bases.sorted.map { "\(literal($0.name)): \(try double($0.value))" })
    file.add("    static let player = \(literal(player))")
    file.add("    static let minimum = \(try double(facts["minimum"]))")
    file.add("    static let maximum = \(try double(facts["maximum"]))")
    file.add("    static let minimumCubeSize = \(smallest)")
    file.add("    static let maximumCubeSize = \(largest)")
    file.add("    // Actual setCubeMobHealth outputs, before saved attributes load.")
    file.addTable("cubeBases", "[[Double]]", try cubeClasses.map {
        row("\($0).setCubeMobHealth", list(try rules[$0]!["bases"].array.map(double)))
    })
    file.addTable("cubeKinds", "[String: Int]", cubeKinds)
    file.add("    // Wolf.applyTamingSideEffects runs after saved attributes for an unowned wolf.")
    file.addTable("untamedBaseOverrides", "[String: Double]", resets)
    file.add("}")

    var proofs = SourceFile(proofs: "GeneratedHealthDefaultProofs")
    proofs.add("// Independent AttributeMap values and actual game load-side-effect method outputs.")
    proofs.add("enum GeneratedHealthDefaultProofs {")
    proofs.add("    static let playerMaximum = \(try double(maximums[player]!))")
    proofs.addTable("defaultMaximums", "[String: Double]", defaults)
    proofs.addTable("cubeMaximums", "[String: [Double]]", cubeMaximums)
    proofs.add("}")
    return [file, proofs]
}

func lightStorage(_ extraction: Extraction) throws -> [SourceFile] {
    let facts = try extraction.facts["lightStorage"]
    let absent = try facts["absentBlockLight"].int, samples = try facts["samples"].array
    guard 0...15 ~= absent, !samples.isEmpty else { throw ToolError("Not a light level, or nothing to check it against") }
    var file = SourceFile(.lightStorage)
    file.add("// BlockLightSectionStorage.getLightValue with no stored layer.")
    file.add("enum GeneratedLightStorage {")
    file.add("    static let absentBlockLight = \(absent)")
    file.add("}")

    var proofs = SourceFile(proofs: "GeneratedLightStorageProofs")
    proofs.add("// Actual game reads from empty block-light storage at varied coordinates.")
    proofs.add("enum GeneratedLightStorageProofs {")
    proofs.addTable("samples", "[(x: Int, y: Int, z: Int, value: Int)]", try samples.map { sample in
        guard try sample["value"].int == absent else { throw ToolError("Empty storage gave two light levels") }
        return "(\(try ["x", "y", "z", "value"].map { String(try sample[$0].int) }.joined(separator: ", ")))"
    })
    proofs.add("}")
    return [file, proofs]
}

func mapColors(_ extraction: Extraction) throws -> [SourceFile] {
    /// Eight to a line, so that a color's place in the table can be counted.
    func rows(_ values: [String]) -> [String] {
        stride(from: 0, to: values.count, by: 8).map { values[$0..<min($0 + 8, values.count)].joined(separator: ", ") }
    }

    let facts = try extraction.facts["mapColors"]
    let colors = try facts["baseColors"].array.map { color in
        guard color != .null else { return "nil" }
        guard 0...0xffffff ~= (try color.int) else { throw ToolError("Not a map color: \(try color.int)") }
        return "0x" + hexadecimal(try color.int, digits: 6, uppercase: true)
    }
    let brightness = try facts["brightness"].array.map { try $0.int }
    let packed = try facts["argb"].array.map { color in
        let color = try color.int
        guard [0, 0xff].contains(color >> 24) else { throw ToolError("Not a drawn map color: \(color)") }
        return "0x" + hexadecimal(color, digits: 8, uppercase: true)
    }
    guard colors.count == 64, colors.contains(where: { $0 != "nil" }), packed.count == 256,
          brightness.count == 4, brightness.allSatisfy({ 0...255 ~= $0 }) else {
        throw ToolError("The saved map palette has a new size")
    }
    var file = SourceFile(.mapColors)
    file.add("// MapColor.byId/col and Brightness.modifier; NONE remains transparent.")
    file.add("enum GeneratedMapColors {")
    file.addTable("baseColors", "[UInt32?]", rows(colors))
    file.add("    static let brightness = \(list(brightness.map(String.init)))")
    file.add("}")

    var proofs = SourceFile(proofs: "GeneratedMapColorProofs")
    proofs.add("// Actual MapColor.getColorFromPackedId outputs, indexed by every saved UInt8.")
    proofs.add("enum GeneratedMapColorProofs {")
    proofs.addTable("argb", "[UInt32]", rows(packed))
    proofs.add("}")
    return [file, proofs]
}

func portalFacts(_ extraction: Extraction) throws -> [SourceFile] {
    var file = SourceFile(.portalFacts)
    file.add("// NetherPortalBlock, PortalForcer, DimensionType codec and WorldBorder methods.")
    file.add("// Runtime dimension scales and saved borders are never bundled.")
    file.add("enum GeneratedPortalFacts {")
    // Whoever reads a constant from the game also names it and chooses its order.
    for facts in try [extraction.facts["portals"].object, extraction.asked["worldBorder"].object] {
        for name in facts.names {
            let value = facts[name]!
            let constant = switch value {
            case .string: try identifier(value)
            case .int(let number) where number > 0: String(number)
            case .decimal(let number) where number >= 0: try double(value)
            default: throw ToolError("Not a portal fact: \(name)")
            }
            file.add("    static let \(name) = \(constant)")
        }
    }
    file.add("}")
    return [file]
}
