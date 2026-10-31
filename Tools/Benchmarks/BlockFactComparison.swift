import ChunkseeKit
import CryptoKit
import Darwin
import Foundation

// Evidence-only component comparison. Both variants compile these exact bytes.
@main struct BlockFactComparison {
    enum Failure: Error { case arguments, missingInput, unreadableRegion, mismatch(String) }

    static func cpu() -> Double {
        var usage = rusage(); getrusage(RUSAGE_SELF, &usage)
        return Double(usage.ru_utime.tv_sec + usage.ru_stime.tv_sec)
            + Double(usage.ru_utime.tv_usec + usage.ru_stime.tv_usec) / 1_000_000
    }
    static func rss() -> Int {
        var usage = rusage(); getrusage(RUSAGE_SELF, &usage); return usage.ru_maxrss
    }
    static func json<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(value)
    }
    static func hash(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    struct SavedState {
        let chunkX: Int, chunkZ: Int, sectionY: Int, paletteIndex: Int
        let state: BlockState
    }
    struct RawFact {
        let air: Bool?, upperFace: Bool?, blockEntityRenderer: Bool?, water: Bool?
        let tints: [BlockTint?]
        init(_ state: BlockState, water: GameTag) {
            air = state.isAir
            upperFace = state.hasSolidUpperFace
            blockEntityRenderer = state.hasBlockEntityRenderer
            self.water = state.containsFluid(in: water)
            tints = (0..<4).map { state.tintSource(at: $0) }
        }
    }
    struct TintProof: Encodable {
        let kind: String
        let rgb: UInt32?
        let channel: String?
        let yOffset: Int?
        init(_ source: BlockTint) {
            switch source {
            case .constant(let color):
                kind = "constant"; rgb = color; channel = nil; yOffset = nil
            case .biome(let biome, let offset):
                kind = "biome"; rgb = nil; yOffset = offset
                switch biome {
                case .grass: channel = "grass"
                case .foliage: channel = "foliage"
                case .dryFoliage: channel = "dryFoliage"
                case .water: channel = "water"
                }
            }
        }
    }
    struct FactProof: Encodable {
        let chunkX: Int, chunkZ: Int, sectionY: Int, paletteIndex: Int
        let id: String, properties: [String: String]
        let air: Bool?, upperFace: Bool?, blockEntityRenderer: Bool?, water: Bool?
        let tints: [TintProof?]
        init(_ saved: SavedState, _ fact: RawFact) {
            chunkX = saved.chunkX; chunkZ = saved.chunkZ
            sectionY = saved.sectionY; paletteIndex = saved.paletteIndex
            id = saved.state.id; properties = saved.state.properties
            air = fact.air; upperFace = fact.upperFace
            blockEntityRenderer = fact.blockEntityRenderer; water = fact.water
            tints = fact.tints.map { $0.map(TintProof.init) }
        }
    }
    struct ContextProof: Encodable {
        struct Member: Encodable { let id: String; let required: Bool }
        let dimension: String
        let minY: Int, height: Int
        let water: [Member]
        let paletteCounts: [String: Int]
    }

    static func main() throws {
        let args = CommandLine.arguments
        guard (args.count == 5 && args[4] == "proof")
                || (args.count == 6 && args[4] == "timing") else { throw Failure.arguments }
        let world = try World(contentsOf: URL(fileURLWithPath: args[1]))
        guard let assets = try GameAssets(contentsOf: URL(fileURLWithPath: args[2])),
              let dimension = world.dimension("overworld"),
              let type = try world.dimensionTypes(assets: assets)[dimension.id],
              type.minY == -64, type.height == 384,
              let water = try world.tags(for: ["minecraft:water"], in: "fluid", assets: assets)["minecraft:water"],
              !water.members.isEmpty else { throw Failure.missingInput }
        let output = URL(fileURLWithPath: args[3], isDirectory: true)
        // The controller must give each invocation a new directory.
        guard !FileManager.default.fileExists(atPath: output.path) else { throw Failure.arguments }
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let timing = args[4] == "timing"
        let expected = timing ? try JSONDecoder().decode([String: String].self,
            from: Data(contentsOf: URL(fileURLWithPath: args[5]))) : [:]
        let regions = [RegionPosition(x: -1, z: -1), .init(x: 0, z: -1), .init(x: 4, z: -2)]
        var states: [RegionPosition: [SavedState]] = [:]
        for region in regions {
            var saved: [SavedState] = []
            try dimension.forEachChunk(regionX: region.x, regionZ: region.z,
                                       skipping: Chunk.keysNotNeededForTerrain) { _, _, nbt in
                let chunk = try Chunk(nbt: nbt)
                for section in chunk.sections {
                    guard let palette = section.blockStates?.palette else { continue }
                    for (index, state) in palette.enumerated() {
                        saved.append(.init(chunkX: chunk.x, chunkZ: chunk.z, sectionY: section.y,
                                           paletteIndex: index, state: state))
                    }
                }
            }
            guard !saved.isEmpty else { throw Failure.unreadableRegion }
            states[region] = saved
        }
        let context = ContextProof(dimension: dimension.id, minY: type.minY, height: type.height,
            water: water.members.map { .init(id: $0.id, required: $0.required) },
            paletteCounts: Dictionary(uniqueKeysWithValues: regions.map {
                ("\($0.x),\($0.z)", states[$0]!.count)
            }))
        let contextData = try json(context), contextHash = hash(contextData)
        if timing, expected["context"] != contextHash { throw Failure.mismatch("context") }
        try contextData.write(to: output.appendingPathComponent("context.json"))
        var proofs = ["context": contextHash], rows: [[String: Any]] = []
        for repetition in 0..<(timing ? 4 : 1) {
            for region in regions {
                for mode in ["scan", "palette-facts"] {
                    try autoreleasepool {
                        let key = "\(mode)/\(region.x),\(region.z)"
                        let saved = states[region]!
                        let start = DispatchTime.now().uptimeNanoseconds, startCPU = cpu()
                        let data: Data, count: Int, wall: Double, elapsedCPU: Double
                        if mode == "scan" {
                            let facts = try dimension.scan(region: region, options: .init(height: type.height))
                            elapsedCPU = cpu() - startCPU
                            wall = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000_000
                            guard facts.formats.unreadableTerrain == 0, facts.formats.legacy == 0,
                                  facts.formats.unreadableEntities == 0, facts.formats.unreadablePointsOfInterest == 0,
                                  !facts.chunks.isEmpty else { throw Failure.unreadableRegion }
                            data = try json(facts); count = facts.chunks.count
                        } else {
                            let found = saved.map { RawFact($0.state, water: water) }
                            elapsedCPU = cpu() - startCPU
                            wall = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000_000
                            data = try json(zip(saved, found).map { FactProof($0.0, $0.1) })
                            count = found.count
                        }
                        let signature = hash(data)
                        if timing, expected[key] != signature { throw Failure.mismatch(key) }
                        if let previous = proofs[key], previous != signature { throw Failure.mismatch(key) }
                        proofs[key] = signature
                        var row: [String: Any] = ["key": key, "mode": mode, "repetition": repetition,
                            "phase": timing ? (repetition == 0 ? "warmup" : "measured") : "proof",
                            "signature": signature, "count": count, "passes": 1,
                            "factCalls": mode == "palette-facts" ? count * 8 : 0,
                            "peakRSSBytes": rss()]
                        if timing { row["wallSeconds"] = wall; row["cpuSeconds"] = elapsedCPU }
                        rows.append(row)
                        if !timing {
                            try data.write(to: output.appendingPathComponent("\(mode)-\(region.x)-\(region.z).json"))
                        }
                    }
                }
            }
        }
        try json(proofs).write(to: output.appendingPathComponent("proof.json"))
        try JSONSerialization.data(withJSONObject: rows, options: [.sortedKeys])
            .write(to: output.appendingPathComponent("records.json"))
        print("Completed \(rows.count) \(timing ? "timing" : "proof") rows")
    }
}
