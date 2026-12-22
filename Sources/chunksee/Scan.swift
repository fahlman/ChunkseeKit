import Foundation
import ChunkseeKit

/// Totals from decoding chunks, mergeable so regions can be scanned independently.
struct ScanTally: Sendable {
    var chunks = 0
    var sections = 0
    var entityChunks = 0
    var errors: [String: Int] = [:]
    var blockCounts: [String: Int] = [:]

    mutating func merge(_ other: ScanTally) {
        chunks += other.chunks
        sections += other.sections
        entityChunks += other.entityChunks
        errors.merge(other.errors, uniquingKeysWith: +)
        blockCounts.merge(other.blockCounts, uniquingKeysWith: +)
    }
}

/// Decodes every chunk in a dimension. Region files are independent, so up to one per core is
/// scanned at a time; each region is read and decoded on a single task.
func scan(_ dimension: ChunkseeKit.Dimension, regions: [ListedRegion]) async -> ScanTally {
    let width = max(1, ProcessInfo.processInfo.activeProcessorCount)
    return await withTaskGroup(of: ScanTally.self) { group in
        var next = regions.startIndex
        func startNext() {
            guard next < regions.endIndex else { return }
            let region = regions[next]
            next += 1
            group.addTask { scanRegion(region, in: dimension) }
        }
        for _ in 0..<width { startNext() }
        var total = ScanTally()
        for await tally in group {
            total.merge(tally)
            startNext()
        }
        return total
    }
}

func scanRegion(_ region: ListedRegion, in dimension: ChunkseeKit.Dimension) -> ScanTally {
    var tally = ScanTally()
    let file: RegionFile
    do { file = try RegionFile(contentsOf: region.url) } catch {
        tally.errors["\(error)", default: 0] += 1
        return tally
    }
    // Nil when the file's name holds numbers no chunk position can match.
    let origin = region.position.chunkOrigin
    for (lx, lz) in file.chunkCoordinates {
        do {
            guard let nbt = try file.chunkNBT(localX: lx, localZ: lz) else { continue }
            let chunk = try Chunk(nbt: nbt)
            guard let origin, chunk.x == origin.x + lx, chunk.z == origin.z + lz else {
                tally.errors["position mismatch", default: 0] += 1
                continue
            }
            tally.chunks += 1
            for section in chunk.sections {
                guard let states = section.blockStates else { continue }
                tally.sections += 1
                for (i, n) in states.paletteCounts().enumerated() { tally.blockCounts[states.palette[i].id, default: 0] += n }
            }
            tally.entityChunks += try dimension.entities(in: chunk).isEmpty ? 0 : 1
        } catch {
            tally.errors["\(error)", default: 0] += 1
        }
    }
    return tally
}

func scanCommand(_ world: World, _ arguments: Arguments) async throws {
        let dims = arguments.dimensions(1, in: world)
        var discovery = RegionDiscovery()
        for dim in dims {
            guard let regions = discovery.files(in: dim) else { continue }
            let tally = await scan(dim, regions: regions)
            print("\(dim.id): \(tally.chunks) chunks, \(tally.sections) sections, \(tally.entityChunks) chunks with entities")
            // Ties sort by name so the output is the same on every run.
            let byCount: ((key: String, value: Int), (key: String, value: Int)) -> Bool = {
                $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key
            }
            for (id, n) in tally.blockCounts.sorted(by: byCount).prefix(8) { print("  \(n)\t\(id)") }
            for (e, n) in tally.errors.sorted(by: byCount) { print("  ERROR ×\(n): \(e)") }
        }
        try discovery.finish()
}
