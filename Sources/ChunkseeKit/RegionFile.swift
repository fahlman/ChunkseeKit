import Foundation

public enum RegionError: Error, Equatable {
    case invalidFileName(String)
    case truncatedHeader
    case chunkOutOfBounds(localX: Int, localZ: Int)
    case invalidChunkLength
    case unknownCompression(UInt8)
    case unsupportedCustomCompression(String)
    case missingExternalChunk(String)
    /// The file was saved, replaced or moved after it was opened with `.neededChunks`. Open it again.
    case changedSinceOpened
}

/// How a chunk's payload is compressed (the byte after its length prefix).
public enum ChunkCompression: UInt8, Sendable {
    case gzip = 1
    case zlib = 2
    case none = 3
    case lz4 = 4
    /// A third-party algorithm, named by a string at the start of the payload.
    case custom = 127
}

/// An Anvil region file (`r.<x>.<z>.mca`): 32×32 chunks in 4 KiB sectors.
/// The same container is used for the `region`, `entities`, and `poi` folders.
public struct RegionFile: Sendable {
    public static let sectorSize = 4096

    /// How much of the file is copied when it's opened. Chunks read the same either way.
    public enum Reading: Sendable {
        /// Everything, once. Best for reading most of a region.
        case wholeFile
        /// Only the header. Each chunk is then read when asked for, through one open file that
        /// tasks can share. Best for a few chunks. The header fits only the file it came from, so
        /// after a save, reading a chunk throws `RegionError.changedSinceOpened`.
        case neededChunks
    }

    public let url: URL
    /// Region coordinates parsed from the file name.
    public let x: Int
    public let z: Int

    private enum Source: Sendable { case copy([UInt8]), file(SourceBytes, header: [UInt8]) }
    private let source: Source
    private let size: Int

    /// Copies the whole file.
    public init(contentsOf url: URL) throws {
        try self.init(contentsOf: url, reading: .wholeFile)
    }

    public init(contentsOf url: URL, reading: Reading) throws {
        guard let (x, z) = Self.parseCoordinates(url.lastPathComponent) else {
            throw RegionError.invalidFileName(url.lastPathComponent)
        }
        self.url = url
        self.x = x
        self.z = z
        switch reading {
        case .wholeFile:
            let bytes = [UInt8](try Data(contentsOf: url))
            size = bytes.count
            try Self.checkHeader(size: size)
            source = .copy(bytes)
        case .neededChunks:
            let file = try SourceBytes(contentsOf: url)
            size = file.count
            try Self.checkHeader(size: size)
            let header = Result { [UInt8](try file.read(0..<min(file.count, 2 * Self.sectorSize))) }
            guard file.isUnchanged else { throw RegionError.changedSinceOpened }
            source = .file(file, header: try header.get())
        }
    }

    /// A zero-length file is a region with no chunks; anything else needs the full header.
    private static func checkHeader(size: Int) throws {
        guard size == 0 || size >= 2 * sectorSize else { throw RegionError.truncatedHeader }
    }

    /// Chunk locations, then save times, at the start of these bytes. Empty for a file with no chunks.
    private var header: [UInt8] {
        switch source {
        case .copy(let bytes): bytes
        case .file(_, let header): header
        }
    }

    private func read(_ range: Range<Int>) throws -> [UInt8] {
        switch source {
        case .copy(let bytes): Array(bytes[range])
        case .file(let file, _): [UInt8](try file.read(range))
        }
    }

    /// Parses `r.<x>.<z>.mca` into region coordinates. Other spellings of the numbers count too, such as
    /// `r.01.0.mca`, so that a listing can show such a file; Minecraft itself opens only `r.1.0.mca`.
    public static func parseCoordinates(_ name: String) -> (x: Int, z: Int)? {
        coordinates(in: name, first: "r", last: "mca")
    }

    /// The region a saved file belongs to: `r.<x>.<z>.mca` itself, or `c.<x>.<z>.mcc`, which holds one of its
    /// chunks that is too large for it. Any other name gives nil, even one that spells the numbers another way.
    public static func region(ofFileNamed name: String) -> RegionPosition? {
        guard let (x, z) = parseCoordinates(name) else { return externalChunk(ofFileNamed: name)?.region }
        let region = RegionPosition(x: x, z: z)
        return name == fileName(of: region) ? region : nil
    }

    /// The name Minecraft gives a region's file.
    static func fileName(of region: RegionPosition) -> String { "r.\(region.x).\(region.z).mca" }

    /// The chunk an external file holds. Only names that a region file would look for count.
    static func externalChunk(ofFileNamed name: String) -> ChunkPosition? {
        guard let (x, z) = coordinates(in: name, first: "c", last: "mcc") else { return nil }
        let chunk = ChunkPosition(x: x, z: z)
        return name == externalFileName(of: chunk) ? chunk : nil
    }

    private static func externalFileName(of chunk: ChunkPosition) -> String { "c.\(chunk.x).\(chunk.z).mcc" }

    private static func coordinates(in name: String, first: String, last: String) -> (x: Int, z: Int)? {
        let parts = name.split(separator: ".")
        guard parts.count == 4, parts[0] == first, parts[3] == last,
              let x = Int(parts[1]), let z = Int(parts[2]) else { return nil }
        return (x, z)
    }

    private func headerInt(_ offset: Int) -> UInt32 {
        let header = header
        guard !header.isEmpty else { return 0 }
        return Self.headerInt(header, at: offset)
    }

    private static func headerInt(_ bytes: [UInt8], at offset: Int = 0) -> UInt32 {
        return UInt32(bytes[offset]) << 24 | UInt32(bytes[offset + 1]) << 16 | UInt32(bytes[offset + 2]) << 8 | UInt32(bytes[offset + 3])
    }

    private static func headerIndex(_ localX: Int, _ localZ: Int) throws -> Int {
        guard (0..<32).contains(localX), (0..<32).contains(localZ) else {
            throw RegionError.chunkOutOfBounds(localX: localX, localZ: localZ)
        }
        return 4 * (localX + localZ * 32)
    }

    /// Whether the chunk at region-local coordinates has been generated.
    public func containsChunk(localX: Int, localZ: Int) -> Bool {
        guard let i = try? Self.headerIndex(localX, localZ) else { return false }
        return headerInt(i) != 0
    }

    /// Region-local coordinates of every chunk present in the file.
    public var chunkCoordinates: [(localX: Int, localZ: Int)] {
        var result = [(localX: Int, localZ: Int)]()
        for z in 0..<32 { for x in 0..<32 where containsChunk(localX: x, localZ: z) { result.append((x, z)) } }
        return result
    }

    /// When the chunk was last saved.
    public func timestamp(localX: Int, localZ: Int) throws -> Date? {
        let seconds = headerInt(Self.sectorSize + (try Self.headerIndex(localX, localZ)))
        return seconds == 0 ? nil : Date(timeIntervalSince1970: TimeInterval(seconds))
    }

    /// Reads the decompressed NBT for a chunk, or `nil` if it hasn't been generated.
    /// Coordinates are region-local (0..<32); use `chunkX & 31` for absolute chunk coordinates.
    public func chunkNBT(localX: Int, localZ: Int) throws -> NBT? {
        try chunkNBT(localX: localX, localZ: localZ, skipping: [])
    }

    /// Like `chunkNBT(localX:localZ:)`, leaving out compound entries named in `skipping` (see
    /// `NBT.read(_:skipping:)` and `Chunk.keysNotNeededForTerrain`).
    public func chunkNBT(localX: Int, localZ: Int, skipping: Set<String>) throws -> NBT? {
        guard let payload = try chunkPayload(localX: localX, localZ: localZ) else { return nil }
        return try NBT.read(payload, skipping: skipping).value
    }

    /// The decompressed (raw NBT) bytes for a chunk.
    public func chunkPayload(localX: Int, localZ: Int) throws -> [UInt8]? {
        let location = headerInt(try Self.headerIndex(localX, localZ))
        let saved = Result { try savedPayload(at: location, localX: localX, localZ: localZ) }
        try checkUnchanged()
        guard let (typeByte, data) = try saved.get() else { return nil }

        guard let compression = ChunkCompression(rawValue: typeByte & 0x7F) else {
            throw RegionError.unknownCompression(typeByte)
        }
        switch compression {
        case .gzip, .zlib: return try Compression.inflate(data)
        case .none: return data
        case .lz4: return try Compression.decodeLZ4BlockStream(data)
        case .custom:
            // Payload starts with the algorithm's name as a u16-length-prefixed string.
            var name = "unknown"
            if data.count >= 2 {
                let n = Int(data[0]) << 8 | Int(data[1])
                if data.count >= 2 + n { name = String(decoding: data[2..<2 + n], as: UTF8.self) }
            }
            throw RegionError.unsupportedCustomCompression(name)
        }
    }

    /// A save can move a chunk or give its sectors to another one. Once an open file changes, neither the
    /// bytes, an error found in them nor an empty location says anything about a chunk. A copy never changes.
    private func checkUnchanged() throws {
        if case .file(let file, _) = source, !file.isUnchanged { throw RegionError.changedSinceOpened }
    }

    /// A chunk's compression byte and still compressed data, or `nil` for an empty location.
    private func savedPayload(at location: UInt32, localX: Int, localZ: Int) throws -> (type: UInt8, data: [UInt8])? {
        guard location != 0 else { return nil }
        let start = Int(location >> 8) * Self.sectorSize
        let sectorCount = Int(location & 0xFF)

        guard start + 5 <= size else { throw RegionError.invalidChunkLength }
        let prefix = try read(start..<(start + 5))
        let length = Int(Int32(bitPattern: Self.headerInt(prefix)))
        guard length >= 1, start + 4 + length <= size,
              sectorCount == 0 || 4 + length <= sectorCount * Self.sectorSize else {
            throw RegionError.invalidChunkLength
        }
        let typeByte = prefix[4]

        guard typeByte & 0x80 != 0 else { return (typeByte, try read((start + 5)..<(start + 4 + length))) }
        // A set high bit means the chunk was too large (>1020 KiB) and lives in c.<x>.<z>.mcc.
        guard let origin = RegionPosition(x: x, z: z).chunkOrigin else {
            throw RegionError.invalidFileName(url.lastPathComponent)
        }
        let name = Self.externalFileName(of: ChunkPosition(x: origin.x + localX, z: origin.z + localZ))
        let contents = try? Data(contentsOf: url.deletingLastPathComponent().appendingPathComponent(name))
        // That file belongs to the region at this path now, which may not be the one still open. The game
        // replaces it just after the region's header, so this chunk's previous save can still be read.
        if case .file(let file, _) = source, (try? GameAssets.SourceIdentity(contentsOf: url)) != file.sourceIdentity {
            throw RegionError.changedSinceOpened
        }
        guard let contents else { throw RegionError.missingExternalChunk(name) }
        return (typeByte, [UInt8](contents))
    }
}

extension RegionFile {
    /// Visits one decoded chunk at a time, with region-local X/Z and raw NBT. Entries named in
    /// `skipping` are omitted, and unreadable individual chunks are skipped. Errors thrown by `body`
    /// propagate immediately, and so does `RegionError.changedSinceOpened`, which says nothing about one
    /// chunk: the visit is incomplete, and no chunk is visited twice.
    public func forEachChunk(skipping: Set<String> = [], _ body: (Int, Int, NBT) throws -> Void) throws {
        try checkUnchanged() // Also for a region that held no chunks when it was opened.
        for (x, z) in chunkCoordinates {
            let nbt: NBT
            do {
                guard let value = try chunkNBT(localX: x, localZ: z, skipping: skipping) else { continue }
                nbt = value
            } catch RegionError.changedSinceOpened { throw RegionError.changedSinceOpened }
            catch { continue }
            try body(x, z, nbt)
        }
    }
}
