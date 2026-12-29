import Foundation

/// One dimension's folder: terrain, entities and points of interest, each a set of region files.
public struct Dimension: Sendable {
    /// Namespaced ID, e.g. `minecraft:the_nether`.
    public let id: String
    public let url: URL

    /// The three sets of region files a dimension keeps.
    public enum Folder: Sendable, CaseIterable {
        /// Blocks, biomes and block entities: `region/`.
        case terrain
        /// Mobs, item frames, minecarts and the like (since 1.17): `entities/`.
        case entities
        /// Beds, workstations, portals and other points of interest: `poi/`.
        case pointsOfInterest
    }

    public var regionDirectory: URL { url.appendingPathComponent("region") }
    public var entitiesDirectory: URL { url.appendingPathComponent("entities") }
    public var poiDirectory: URL { url.appendingPathComponent("poi") }

    public func directory(_ folder: Folder) -> URL {
        switch folder {
        case .terrain: regionDirectory
        case .entities: entitiesDirectory
        case .pointsOfInterest: poiDirectory
        }
    }

    /// Discovery status belongs to one folder, independently of the dimension's other folders.
    public struct RegionFileListing: Sendable {
        public let files: [(x: Int, z: Int, url: URL)]
        /// The `c.<x>.<z>.mcc` files beside them, by the region that holds each chunk and sorted by coordinates. The game
        /// saves a chunk there when it is too large for its region file, so a cache of a region depends on them too.
        /// A region without such a file has no entry. A file left behind by an earlier save is listed like any other.
        public let externalChunkFiles: [RegionPosition: [URL]]
        /// A missing folder is a complete empty listing. Other failures cannot establish removal.
        public let isComplete: Bool
    }

    /// Coordinates and URLs of every region file in a folder, sorted by coordinates.
    /// Failed listings return no files; refreshing clients use `readRegionFiles` to retain uncertainty.
    public func regionFiles(_ folder: Folder = .terrain) -> [(x: Int, z: Int, url: URL)] {
        readRegionFiles(folder).files
    }

    /// Lists one folder without treating an unreadable folder as a successful empty result.
    public func readRegionFiles(_ folder: Folder = .terrain) -> RegionFileListing {
        let directory = directory(folder)
        let names: [String]
        do { names = try FileManager.default.contentsOfDirectory(atPath: directory.path) }
        catch {
            let code = (error as? CocoaError)?.code
            return RegionFileListing(files: [], externalChunkFiles: [:], isComplete: code == .fileReadNoSuchFile || code == .fileNoSuchFile)
        }
        let files: [(x: Int, z: Int, url: URL)] = names.compactMap { name in
            RegionFile.parseCoordinates(name).map { ($0.x, $0.z, directory.appendingPathComponent(name)) }
        }.sorted { ($0.x, $0.z) < ($1.x, $1.z) }
        let external = names.compactMap { name in
            RegionFile.externalChunk(ofFileNamed: name).map { (chunk: $0, url: directory.appendingPathComponent(name)) }
        }.sorted { ($0.chunk.x, $0.chunk.z) < ($1.chunk.x, $1.chunk.z) }
        return RegionFileListing(files: files, externalChunkFiles: Dictionary(grouping: external, by: \.chunk.region).mapValues { $0.map(\.url) },
                                 isComplete: true)
    }

    /// URL of a region file at region coordinates (not chunk or block coordinates).
    /// This only constructs a path; the file and its parent folder need not exist.
    public func regionURL(_ folder: Folder = .terrain, x: Int, z: Int) -> URL {
        regionURL(folder, at: RegionPosition(x: x, z: z))
    }

    public func regionURL(_ folder: Folder = .terrain, at position: RegionPosition) -> URL {
        directory(folder).appendingPathComponent(RegionFile.fileName(of: position))
    }

    /// The region file at region coordinates in a folder, if it exists.
    public func region(_ folder: Folder = .terrain, x: Int, z: Int) throws -> RegionFile? {
        try region(folder, x: x, z: z, reading: .wholeFile)
    }

    /// The same region, copying only as much as `reading` says. `.neededChunks` suits a few chunks.
    public func region(_ folder: Folder = .terrain, x: Int, z: Int, reading: RegionFile.Reading) throws -> RegionFile? {
        let url = regionURL(folder, x: x, z: z)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try RegionFile(contentsOf: url, reading: reading)
    }

    /// Visits one decoded chunk at a time, with region-local X/Z and raw NBT. Entries named in
    /// `skipping` are omitted. Missing regions are empty; unreadable individual chunks are skipped.
    /// Opening errors and errors thrown by `body` (including cancellation) propagate immediately.
    public func forEachChunk(_ folder: Folder = .terrain, regionX: Int, regionZ: Int,
                             skipping: Set<String> = [], _ body: (Int, Int, NBT) throws -> Void) throws {
        try region(folder, x: regionX, z: regionZ)?.forEachChunk(skipping: skipping, body)
    }

    /// The chunk at absolute chunk coordinates, or `nil` if it hasn't been generated.
    public func chunk(x: Int, z: Int) throws -> Chunk? { try chunk(at: ChunkPosition(x: x, z: z)) }

    public func chunk(at position: ChunkPosition) throws -> Chunk? {
        try rawChunk(.terrain, at: position).map(Chunk.init(nbt:))
    }

    /// The block at absolute world coordinates. Loads the chunk each call; cache `Chunk`s for bulk reads.
    public func block(x: Int, y: Int, z: Int) throws -> BlockState? {
        try block(at: BlockPosition(blockX: x, blockY: y, blockZ: z))
    }

    public func block(at position: BlockPosition) throws -> BlockState? {
        try chunk(at: position.chunk)?.block(x: position.x & 15, y: position.y, z: position.z & 15)
    }

    /// Entities saved in the given chunk, including older terrain-embedded records.
    /// Includes nested passengers, parent before children in saved order. Each raw compound
    /// retains its Passengers field; do not traverse it again when consuming this flat list.
    public func entities(chunkX: Int, chunkZ: Int) throws -> [NBT] {
        try entityChunks(x: chunkX, z: chunkZ).flatMap { EntityTraversal.flatten($0["Entities"]?.list ?? []) }
    }

    /// The same query using terrain from this dimension with entity fields retained, avoiding a second
    /// region read. The separate entity file is read normally; raw entity fields stay intact.
    public func entities(in chunk: Chunk) throws -> [NBT] {
        var result = EntityTraversal.flatten(chunk.embeddedEntityChunk?["Entities"]?.list ?? [])
        if let separate = try entityChunk(x: chunk.x, z: chunk.z) {
            result += EntityTraversal.flatten(separate["Entities"]?.list ?? [])
        }
        return result
    }

    /// Each source keeps its own DataVersion. Reading both also retains mixed-format regions.
    func entityChunks(x: Int, z: Int) throws -> [NBT] {
        let position = ChunkPosition(x: x, z: z)
        var result: [NBT] = []
        if let terrain = try rawChunk(.terrain, at: position, skipping: Chunk.keysNotNeededForEmbeddedEntities),
           let entities = SavedChunkFields(terrain).embeddedEntityChunk { result.append(entities) }
        if let separate = try entityChunk(x: x, z: z) { result.append(separate) }
        return result
    }

    /// Shared raw read so creature decoding retains the entity chunk's DataVersion.
    func entityChunk(x: Int, z: Int) throws -> NBT? {
        try rawChunk(.entities, at: ChunkPosition(x: x, z: z))
    }

    private func rawChunk(_ folder: Folder, at position: ChunkPosition,
                          skipping: Set<String> = []) throws -> NBT? {
        func read() throws -> NBT? {
            try region(folder, x: position.region.x, z: position.region.z, reading: .neededChunks)?
                .chunkNBT(localX: position.localX, localZ: position.localZ, skipping: skipping)
        }
        // The game may save between the header and the chunk. The second try reads the saved file.
        do { return try read() } catch RegionError.changedSinceOpened { return try read() }
    }
}

extension Chunk {
    static let keysNotNeededForEmbeddedEntities: Set<String> = keysNotNeededForTerrain
        .subtracting(["entities", "Entities"])
        .union(["sections", "Sections", "Heightmaps", "Structures", "TileEntities", "Biomes"])
}
