import Foundation
import ChunkseeKit

/// Commands that read terrain: chunks, blocks, structures and time spent.

func chunkCommand(_ world: World, _ arguments: Arguments) throws {
        let (cx, cz) = (arguments.int(1), arguments.int(2))
        guard let chunk = try arguments.dimension(3, in: world).chunk(x: cx, z: cz) else { fail("chunk \(cx), \(cz) not generated") }
        print("Chunk \(chunk.x), \(chunk.z)  data version \(chunk.dataVersion.map(String.init) ?? "?")  status \(chunk.status ?? "?")")
        print("Block entities: \(chunk.blockEntities.count)")
        for s in chunk.sections {
            guard let states = s.blockStates else { continue }
            if states.palette.allSatisfy({ $0.isAir == true }) { continue }
            let names = states.palette.map(\.description)
            let biomes = s.biomes?.palette.joined(separator: ", ") ?? "-"
            print("  section y=\(s.y): \(names.count) states (\(states.bitsPerEntry) bits), biomes [\(biomes)]")
            for n in names.prefix(8) { print("    \(n)") }
            if names.count > 8 { print("    … \(names.count - 8) more") }
        }
}

func blockCommand(_ world: World, _ arguments: Arguments) throws {
        let (x, y, z) = (arguments.int(1), arguments.int(2), arguments.int(3))
        let dim = arguments.dimension(4, in: world)
        let position = BlockPosition(blockX: x, blockY: y, blockZ: z)
        guard let chunk = try dim.chunk(at: position.chunk) else { fail("chunk not generated") }
        print("Block: \(chunk.block(x: x & 15, y: y, z: z & 15)?.description ?? "none")")
        print("Biome: \(chunk.biome(x: x & 15, y: y, z: z & 15) ?? "none")")
        if let be = chunk.blockEntity(x: x, y: y, z: z) { print("Block entity: \(be.id ?? "?")") }
}

func timeCommand(_ world: World, _ arguments: Arguments) async throws {
        // Chunks where players spent the most time; regions are read in parallel.
        let dim = arguments.dimension(1, in: world)
        var discovery = RegionDiscovery()
        guard let regions = discovery.files(in: dim) else { return try discovery.finish() }
        let read = await withTaskGroup(of: (region: ListedRegion, chunks: Result<[ChunkTime], any Error>).self) { group in
            for region in regions {
                group.addTask {
                    // Read into a local first: Swift 6.4 release builds can misread values captured
                    // next to an awaited call in task-group children (see fahlman/Chunksee#6).
                    let chunks = Result { try chunkTimes(in: region) }
                    return (region, chunks)
                }
            }
            var all: [(region: ListedRegion, chunks: Result<[ChunkTime], any Error>)] = []
            for await region in group { all.append(region) }
            return all
        }
        // Regions finish in any order. Sorting them, and then the ties, keeps the output the same on every run.
        var chunks: [ChunkTime] = []
        for (region, found) in read.sorted(by: {
            ($0.region.position.x, $0.region.position.z) < ($1.region.position.x, $1.region.position.z)
        }) {
            chunks += discovery.records(from: found, in: region) ?? []
        }
        print("\(chunks.count) chunks with time recorded")
        for chunk in chunks.sorted(by: {
            ($1.ticks, $0.position.x, $0.position.z) < ($0.ticks, $1.position.x, $1.position.z)
        }).prefix(10) {
            print("  chunk \(chunk.position.x), \(chunk.position.z) (blocks \(chunk.block.x), \(chunk.block.z)): \(chunk.ticks / 72_000) hours")
        }
        try discovery.finish()
}

private struct ChunkTime: Sendable {
    let position: ChunkPosition
    let block: (x: Int, z: Int)
    let ticks: Int
}

private struct PositionOutOfRange: Error, CustomStringConvertible {
    let description = "its chunks' positions are too large"
}

/// The chunks of one region where players have spent time.
private func chunkTimes(in region: ListedRegion) throws -> [ChunkTime] {
    // A file can be named with any numbers, so its chunk and block positions may not fit.
    guard let origin = region.position.chunkOrigin else { throw PositionOutOfRange() }
    return try RegionFile(contentsOf: region.url).inhabitedTimes().enumerated().compactMap { index, ticks in
        guard ticks > 0 else { return nil }
        let position = ChunkPosition(x: origin.x + index % 32, z: origin.z + index / 32)
        guard let block = position.blockOrigin else { throw PositionOutOfRange() }
        return ChunkTime(position: position, block: block, ticks: ticks)
    }
}

func structuresCommand(_ world: World, _ arguments: Arguments) throws {
        let dims = arguments.dimensions(1, in: world)
        var discovery = RegionDiscovery()
        for dim in dims {
            guard let regions = discovery.files(in: dim) else { continue }
            var byKind: [String: [StructureStart]] = [:]
            for region in regions {
                let starts = discovery.records(in: region) { file in
                    var starts: [StructureStart] = []
                    try file.forEachChunk(skipping: Chunk.keysNotNeededForStructures) { _, _, nbt in
                        guard let chunk = try? Chunk(nbt: nbt), chunk.isFullyGenerated else { return }
                        starts += chunk.structureStarts
                    }
                    return starts
                }
                for start in starts ?? [] { byKind[start.id, default: []].append(start) }
            }
            print("\(dim.id): \(byKind.values.reduce(0) { $0 + $1.count }) structures")
            for (id, starts) in byKind.sorted(by: { byCount(($0.key, $0.value.count), ($1.key, $1.value.count)) }) {
                let places = starts.prefix(4).compactMap(\.bounds).compactMap { box -> String? in
                    // BlockBox includes both endpoints; the center is halfway between its outer faces.
                    guard let x = BlockPosition.coordinate(containing: (Double(box.minX) + Double(box.maxX) + 1) / 2),
                          let z = BlockPosition.coordinate(containing: (Double(box.minZ) + Double(box.maxZ) + 1) / 2) else { return nil }
                    return "(\(x), \(z))"
                }
                print("  \(starts.count)\t\(id)  \(places.joined(separator: " "))\(starts.count > 4 ? " …" : "")")
            }
        }
        try discovery.finish()
}
