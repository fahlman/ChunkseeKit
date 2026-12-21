import Foundation

public enum RegionError: Error, Equatable {
    case invalidFileName(String)
    case truncatedHeader
    case chunkOutOfBounds(localX: Int, localZ: Int)
    case invalidChunkLength
    case unknownCompression(UInt8)
    case unsupportedCustomCompression(String)
    case missingExternalChunk(String)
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
        /// tasks can share. Best for a few chunks. Open the region again to see later saves.
        case neededChunks
    }

    public let url: URL
    /// Region coordinates parsed from the file name.
    public let x: Int
    public let z: Int

    private enum Source: Sendable { case copy([UInt8]), file(SourceBytes) }
    private let source: Source
    private let size: Int
    /// Chunk locations, then save times. Empty for a file with no chunks.
    private let header: [UInt8]

    public init(contentsOf url: URL, reading: Reading = .wholeFile) throws {
        guard let (x, z) = Self.parseCoordinates(url.lastPathComponent) else {
            throw RegionError.invalidFileName(url.lastPathComponent)
        }
        self.url = url
        self.x = x
        self.z = z
        switch reading {
        case .wholeFile:
            let bytes = [UInt8](try Data(contentsOf: url))
            source = .copy(bytes)
            size = bytes.count
        case .neededChunks:
            let file = try SourceBytes(contentsOf: url)
            source = .file(file)
            size = file.count
        }
        // A zero-length file is a region with no chunks; anything else needs the full header.
        guard size == 0 || size >= 2 * Self.sectorSize else { throw RegionError.truncatedHeader }
        header = size == 0 ? [] : try Self.read(0..<2 * Self.sectorSize, from: source)
    }

    private static func read(_ range: Range<Int>, from source: Source) throws -> [UInt8] {
        switch source {
        case .copy(let bytes): Array(bytes[range])
        case .file(let file): [UInt8](try file.read(range))
        }
    }

    /// Parses `r.<x>.<z>.mca` into region coordinates.
    public static func parseCoordinates(_ name: String) -> (x: Int, z: Int)? {
        let parts = name.split(separator: ".")
        guard parts.count == 4, parts[0] == "r", parts[3] == "mca",
              let x = Int(parts[1]), let z = Int(parts[2]) else { return nil }
        return (x, z)
    }

    private func headerInt(_ offset: Int) -> UInt32 {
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
        guard location != 0 else { return nil }
        let start = Int(location >> 8) * Self.sectorSize
        let sectorCount = Int(location & 0xFF)

        guard start + 5 <= size else { throw RegionError.invalidChunkLength }
        let prefix = try Self.read(start..<(start + 5), from: source)
        let length = Int(Int32(bitPattern: Self.headerInt(prefix)))
        guard length >= 1, start + 4 + length <= size,
              sectorCount == 0 || 4 + length <= sectorCount * Self.sectorSize else {
            throw RegionError.invalidChunkLength
        }
        let typeByte = prefix[4]

        // A set high bit means the chunk was too large (>1020 KiB) and lives in c.<x>.<z>.mcc.
        let data: [UInt8]
        if typeByte & 0x80 != 0 {
            let name = "c.\(x * 32 + localX).\(z * 32 + localZ).mcc"
            let external = url.deletingLastPathComponent().appendingPathComponent(name)
            guard let contents = try? Data(contentsOf: external) else { throw RegionError.missingExternalChunk(name) }
            data = [UInt8](contents)
        } else {
            data = try Self.read((start + 5)..<(start + 4 + length), from: source)
        }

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
}
