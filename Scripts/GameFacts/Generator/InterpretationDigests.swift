import Foundation
import ToolSupport

/// A stored result of ChunkseeKit's that has to be made again when the facts behind it change.
enum CacheDomain: String, CaseIterable {
    case terrain, light, assets, regionFacts
}

/// Every generated file the library ships. A new one doesn't compile until `domains` says which
/// stored results use it. This records code dependencies; it is not a list of game content.
enum LibraryFile: String, CaseIterable {
    case dyeColor = "DyeColor"
    case mobAppearance = "GeneratedMobAppearance"
    case creatureColors = "GeneratedCreatureColors"
    case enchantmentEffects = "GeneratedEnchantmentEffects"
    case itemModelFacts = "GeneratedItemModelFacts"
    case blockDefaults = "GeneratedBlockDefaults"
    case blockModelSeeds = "GeneratedBlockModelSeeds"
    case blockTints = "GeneratedBlockTints"
    case blockFluids = "GeneratedBlockFluids"
    case airBlocks = "GeneratedAirBlocks"
    case blockEntityRenderers = "GeneratedBlockEntityRenderers"
    case specialItemModels = "GeneratedSpecialItemModels"
    case spawnEggs = "GeneratedSpawnEggs"
    case blockItems = "GeneratedBlockItems"
    case equipmentFacts = "GeneratedEquipmentFacts"
    case tradingFacts = "GeneratedTradingFacts"
    case mobSpawnFacts = "GeneratedMobSpawnFacts"
    case statisticUnits = "GeneratedStatisticUnits"
    case potionColors = "GeneratedPotionColors"
    case healthDefaults = "GeneratedHealthDefaults"
    case lightStorage = "GeneratedLightStorage"
    case mapColors = "GeneratedMapColors"
    case legacyContentIDs = "GeneratedLegacyContentIDs"
    case nonBlockDefinitions = "GeneratedNonBlockDefinitions"
    case portalFacts = "GeneratedPortalFacts"
    case saveRenames = "GeneratedSaveRenames"
    case savedText = "GeneratedSavedText"
    case legacyChunkFacts = "GeneratedLegacyChunkFacts"

    var path: String { "Sources/ChunkseeKit/\(rawValue).swift" }

    var domains: Set<CacheDomain> {
        switch self {
        case .airBlocks: [.terrain]
        case .lightStorage: [.light]
        case .blockEntityRenderers, .blockItems, .blockModelSeeds, .blockTints, .creatureColors, .mapColors,
             .mobSpawnFacts, .nonBlockDefinitions, .portalFacts, .potionColors, .spawnEggs, .specialItemModels: [.assets]
        case .equipmentFacts, .healthDefaults, .mobAppearance, .savedText: [.regionFacts]
        case .blockDefaults, .blockFluids: [.terrain, .assets]
        case .dyeColor, .enchantmentEffects, .itemModelFacts, .legacyContentIDs, .tradingFacts: [.assets, .regionFacts]
        case .legacyChunkFacts: [.terrain, .light, .regionFacts]
        case .saveRenames: [.terrain, .assets, .regionFacts]
        // Player statistics aren't kept in any of these.
        case .statisticUnits: []
        }
    }
}

/// One identity per domain, from the exact text of the files it uses. A change in the game's facts
/// or in how this tool writes them can't keep an old identity; a formatting change can retire a
/// stored result that was still right. Tests' expected results and `source.json` play no part.
func interpretationDigests(_ texts: [LibraryFile: String]) throws -> [CacheDomain: String] {
    let missing = LibraryFile.allCases.filter { texts[$0] == nil }
    guard missing.isEmpty else {
        throw ToolError("Not generated: " + missing.map(\.rawValue).joined(separator: ", "))
    }
    var digests = [CacheDomain: String]()
    for domain in CacheDomain.allCases {
        var used = JSON.Object()
        for file in LibraryFile.allCases where file.domains.contains(domain) {
            _ = used.append(file.rawValue + ".swift", .string(texts[file]!))
        }
        digests[domain] = sha256(Data(JSON.object(used).text(asciiOnly: false).utf8))
    }
    return digests
}

func interpretationDigestFile(_ texts: [LibraryFile: String]) throws -> SourceFile {
    let digests = try interpretationDigests(texts)
    var file = SourceFile.interpretationDigests
    file.add("// SHA-256 of each domain's generated production facts.")
    file.add("enum GeneratedInterpretationDigests {")
    for domain in CacheDomain.allCases {
        file.add("    static let \(domain) = \(literal(digests[domain]!))")
    }
    file.add("}")
    return file
}
