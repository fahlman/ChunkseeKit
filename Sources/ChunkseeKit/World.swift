import Foundation

public enum WorldError: Error, Equatable {
    case missingLevelDat
    case invalidLevelDat
}

/// A Java Edition world folder. Supports the 26.1+ layout (`dimensions/minecraft/overworld`,
/// `players/data`) and falls back to the older layout (`region/`, `DIM-1`, `playerdata/`).
public struct World: Sendable {
    public let url: URL
    public let level: LevelInfo

    /// Reads `level.dat`, or the game's previous save of it when that file is missing or damaged.
    public init(contentsOf url: URL) throws {
        self.url = url
        guard let saved = try BackedUpFile.read(url.appendingPathComponent("level.dat"), as: LevelInfo.init) else {
            throw WorldError.missingLevelDat
        }
        level = saved.contents
    }

    /// The saved worlds under a Minecraft folder: each folder with a `level.dat` or its backup inside a `saves`
    /// folder. The launcher gives every installation its own game folder (`saves` directly under
    /// `~/Library/Application Support/minecraft`, or deeper, such as `vanilla/release/saves`), so
    /// `saves` folders up to `depth` levels below `folder` are found. A `saves` folder chosen
    /// directly counts too. `backups` folders, which hold copies of worlds, aren't searched.
    public static func saved(under folder: URL, depth: Int = 3) -> [URL] {
        let fileManager = FileManager.default
        func folders(in dir: URL) -> [URL] {
            ((try? fileManager.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.isDirectoryKey],
                                                    options: [.skipsHiddenFiles])) ?? [])
                .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
        }
        func worlds(in saves: URL) -> [URL] {
            folders(in: saves).filter { BackedUpFile.exists($0.appendingPathComponent("level.dat")) }
        }
        if folder.lastPathComponent == "saves" { return worlds(in: folder).sorted { $0.path < $1.path } }
        var found: [URL] = []
        var level = [folder]
        for _ in 0...max(0, depth) {
            var next: [URL] = []
            for dir in level {
                for child in folders(in: dir) {
                    switch child.lastPathComponent {
                    case "saves": found += worlds(in: child)
                    case "backups": continue
                    default: next.append(child)
                    }
                }
            }
            level = next
        }
        return found.sorted { $0.path < $1.path }
    }

    /// True when the world uses the 26.1+ folder layout.
    public var usesDimensionsFolderForVanilla: Bool {
        exists("dimensions/minecraft/overworld")
    }

    private func exists(_ relative: String) -> Bool {
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.appendingPathComponent(relative).path, isDirectory: &isDir) && isDir.boolValue
    }

    /// All dimensions with a folder on disk, vanilla first.
    public func dimensions() -> [Dimension] {
        var result = [Dimension]()
        var seen = Set<String>()
        for id in ["minecraft:overworld", "minecraft:the_nether", "minecraft:the_end"] {
            if let d = dimension(id) { result.append(d); seen.insert(id) }
        }
        // Everything under dimensions/<namespace>/<path>/. Paths may contain '/', so walk for region-like folders.
        let root = url.appendingPathComponent("dimensions")
        let fm = FileManager.default
        for ns in ((try? fm.contentsOfDirectory(atPath: root.path)) ?? []).sorted() {
            var stack = [(path: "", dir: root.appendingPathComponent(ns))]
            while let (path, dir) = stack.popLast() {
                let children = ((try? fm.contentsOfDirectory(atPath: dir.path)) ?? []).sorted()
                if !path.isEmpty, children.contains(where: { ["region", "entities", "poi"].contains($0) }) {
                    let id = "\(ns):\(path)"
                    if seen.insert(id).inserted { result.append(Dimension(id: id, url: dir)) }
                    continue
                }
                for child in children.reversed() where child != "data" {
                    var isDir: ObjCBool = false
                    let childURL = dir.appendingPathComponent(child)
                    if fm.fileExists(atPath: childURL.path, isDirectory: &isDir), isDir.boolValue {
                        stack.append((path.isEmpty ? child : path + "/" + child, childURL))
                    }
                }
            }
        }
        return result
    }

    /// Looks up a dimension by namespaced ID (`minecraft:overworld`, `overworld`, `mymod:mining`).
    /// Missing dimensions and empty namespace/path components return nil.
    public func dimension(_ id: String) -> Dimension? {
        guard !id.hasPrefix(":"), let identifier = Identifier(id), !identifier.path.isEmpty else { return nil }
        let full = identifier.description
        let modern = "dimensions/\(identifier.namespace)/\(identifier.path)"
        if exists(modern) { return Dimension(id: full, url: url.appendingPathComponent(modern)) }
        // Pre-26.1 locations of the vanilla dimensions.
        switch full {
        case "minecraft:overworld" where exists("region"): return Dimension(id: full, url: url)
        case "minecraft:the_nether" where exists("DIM-1"): return Dimension(id: full, url: url.appendingPathComponent("DIM-1"))
        case "minecraft:the_end" where exists("DIM1"): return Dimension(id: full, url: url.appendingPathComponent("DIM1"))
        default: return nil
        }
    }

    // MARK: Players

    /// Directory of `<uuid>.dat` player files: `players/data` (26.1+) or `playerdata`.
    public var playerDataDirectory: URL {
        exists("players/data") || !exists("playerdata")
            ? url.appendingPathComponent("players/data")
            : url.appendingPathComponent("playerdata")
    }

    /// The players with a saved file, and whether the folder of player files could be listed.
    public struct PlayerFileListing: Sendable {
        public let uuids: [UUID]
        /// A missing folder is a complete empty listing. Other failures cannot establish removal.
        public let isComplete: Bool
    }

    /// UUIDs of every player with saved data, including one whose previous save is all that's left.
    /// A folder that can't be listed gives none; `readPlayerUUIDs` says so.
    public func playerUUIDs() -> [UUID] {
        readPlayerUUIDs().uuids
    }

    /// Lists the same players without treating an unreadable folder as a world with none.
    public func readPlayerUUIDs() -> PlayerFileListing {
        let listing = FolderListing(playerDataDirectory)
        let uuids = listing.names.compactMap { name -> UUID? in
            guard let suffix = [".dat", ".dat_old"].first(where: { name.hasSuffix($0) }) else { return nil }
            return UUID(uuidString: String(name.dropLast(suffix.count)))
        }
        return PlayerFileListing(uuids: Set(uuids).sorted { $0.uuidString < $1.uuidString }, isComplete: listing.isComplete)
    }

    /// The player's own file, or the game's previous save of it when that one is missing or damaged.
    func playerFile(_ uuid: UUID) throws -> (contents: NBT, lastSaved: Date?)? {
        try BackedUpFile.read(playerDataDirectory.appendingPathComponent(uuid.uuidString.lowercased() + ".dat")) { nbt in
            // The game refuses any other root too (`NbtIo.read`).
            guard nbt.compound != nil else { throw NBTError.invalidRootTag(NBTTagType.list.rawValue) }
            return nbt
        }
    }

    /// A player's saved data. When an older singleplayer world has no usable file for them, falls back to
    /// `level.dat`'s `Player`, as `players()` does; without that either, a damaged file's error is thrown.
    public func playerData(_ uuid: UUID) throws -> NBT? {
        let file = Result { try playerFile(uuid) }
        if let saved = try? file.get() { return saved.contents }
        if let embedded = level.nbt["Player"], embedded.compound != nil,
           (embedded.uuid ?? level.singleplayerUUID) == uuid { return embedded }
        return try file.get()?.contents
    }

    /// A player's advancements or statistics JSON (`kind` is `"advancements"` or `"stats"`).
    public func playerJSON(_ uuid: UUID, kind: String) -> URL? {
        let name = uuid.uuidString.lowercased() + ".json"
        for dir in ["players/\(kind)", kind] {
            let file = url.appendingPathComponent(dir).appendingPathComponent(name)
            if FileManager.default.fileExists(atPath: file.path) { return file }
        }
        return nil
    }

    // MARK: Saved data

    /// Reads a world-level saved-data file, e.g. `savedData("game_rules")` → `data/minecraft/game_rules.dat`.
    /// Falls back to the pre-26.1 flat `data/<name>.dat` location.
    public func savedData(_ name: String, namespace: String = "minecraft") throws -> NBT? {
        try Self.readSavedData(name, namespace: namespace, at: url, includingFlatFile: true)
    }

    /// The border/fight file readers support the namespaced layout. They opt out of the older
    /// world-file fallback rather than reinterpret a flat dimension file.
    static func readSavedData(_ name: String, namespace: String = "minecraft", at root: URL,
                              includingFlatFile: Bool) throws -> NBT? {
        let modern = "data/\(namespace)/\(name).dat"
        for relative in includingFlatFile ? [modern, "data/\(name).dat"] : [modern] {
            let file = root.appendingPathComponent(relative)
            if FileManager.default.fileExists(atPath: file.path) { return try NBT.read(contentsOf: file) }
        }
        return nil
    }

    /// The world seed: from `data/minecraft/world_gen_settings.dat` (26.1+) or `level.dat` (older).
    /// Before 1.16 `level.dat` holds it as `RandomSeed`, which `WorldGenSettingsFix` moves on upgrade.
    public func seed() throws -> Int64? {
        func find(_ nbt: NBT?) -> Int64? {
            guard let nbt else { return nil }
            if case .long(let v)? = nbt["seed"] { return v }
            return nbt.compound?.values.lazy.compactMap { $0.compound != nil ? find($0) : nil }.first
        }
        return find(try savedData("world_gen_settings")) ?? find(level.nbt["WorldGenSettings"])
            ?? level.nbt["RandomSeed"]?.int.map(Int64.init)
    }
}
