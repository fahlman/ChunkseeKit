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
        has("dimensions/minecraft/overworld")
    }

    /// Whether the world has something at this path, even if it can't be read. A folder of the current layout that
    /// can't be read is still the world's: its older counterpart could only hold older saves.
    private func has(_ relative: String) -> Bool {
        !url.appendingPathComponent(relative).isMissing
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
        if has(modern) { return Dimension(id: full, url: url.appendingPathComponent(modern)) }
        // Pre-26.1 locations of the vanilla dimensions.
        switch full {
        case "minecraft:overworld" where has("region"): return Dimension(id: full, url: url)
        case "minecraft:the_nether" where has("DIM-1"): return Dimension(id: full, url: url.appendingPathComponent("DIM-1"))
        case "minecraft:the_end" where has("DIM1"): return Dimension(id: full, url: url.appendingPathComponent("DIM1"))
        default: return nil
        }
    }

    // MARK: Players

    /// Directory of `<uuid>.dat` player files: `players/data` (26.1+), or `playerdata` when only that one is there.
    public var playerDataDirectory: URL {
        url.appendingPathComponent(!has("players/data") && has("playerdata") ? "playerdata" : "players/data")
    }

    /// The players with a saved file, and whether the folder of player files could be listed.
    public struct PlayerFileListing: Sendable {
        public let uuids: [UUID]
        /// The folder that was listed, or couldn't be.
        public let directory: URL
        /// A missing folder is a complete empty listing. Other failures cannot establish removal.
        public var isComplete: Bool { failure == nil }
        let failure: (any Error)?
        /// Each player's file under every name it was listed by, the one the game writes first. A `.dat_old` alone
        /// counts as the `.dat` it backs up.
        let files: [UUID: [URL]]
    }

    /// UUIDs of every player with saved data, including one whose previous save is all that's left.
    /// A folder that can't be listed gives none; `readPlayerUUIDs` says so.
    public func playerUUIDs() -> [UUID] {
        readPlayerUUIDs().uuids
    }

    /// Lists the same players without treating an unreadable folder as a world with none.
    public func readPlayerUUIDs() -> PlayerFileListing {
        let directory = playerDataDirectory, listing = FolderListing(directory)
        let files = Self.playerFiles(named: listing.names).mapValues { $0.map { directory.appendingPathComponent($0) } }
        return PlayerFileListing(uuids: files.keys.sorted { $0.uuidString < $1.uuidString }, directory: directory,
                                 failure: listing.failure, files: files)
    }

    /// The `.dat` names of each player in a listing. On a volume that tells upper and lower case apart, one player
    /// can have several; the lowercase one, which the game writes, comes first.
    static func playerFiles(named names: [String]) -> [UUID: [String]] {
        var stems: [UUID: Set<String>] = [:]
        for name in names {
            guard let suffix = [".dat", ".dat_old"].first(where: { name.hasSuffix($0) }) else { continue }
            let stem = String(name.dropLast(suffix.count))
            if let uuid = UUID(uuidString: stem) { stems[uuid, default: []].insert(stem) }
        }
        return stems.mapValues { stems in
            let own = stems.filter { $0 == $0.lowercased() }
            return (own.sorted() + stems.subtracting(own).sorted()).map { $0 + ".dat" }
        }
    }

    /// What the first of a player's files holds, or the game's previous save of it when that one is missing or
    /// damaged. A later file is read only when nothing is left of the ones before it.
    static func readPlayer(from files: [URL]) throws -> (contents: NBT, lastSaved: Date?)? {
        for file in files {
            let saved = try BackedUpFile.read(file) { nbt in
                // The game refuses any other root too (`NbtIo.read`).
                guard nbt.compound != nil else { throw NBTError.invalidRootTag(NBTTagType.list.rawValue) }
                return nbt
            }
            if let saved { return saved }
        }
        return nil
    }

    /// The same for one player, whose file is listed only when it isn't found by the name the game writes.
    private func playerFile(_ uuid: UUID) throws -> (contents: NBT, lastSaved: Date?)? {
        let own = playerDataDirectory.appendingPathComponent(uuid.uuidString.lowercased() + ".dat")
        if let saved = try Self.readPlayer(from: [own]) { return saved }
        let listing = readPlayerUUIDs()
        if let failure = listing.failure { throw failure }
        return try Self.readPlayer(from: listing.files[uuid] ?? [])
    }

    /// A player's saved data. When an older singleplayer world has no usable file for them, falls back to
    /// `level.dat`'s `Player`, as `players()` does. Without that either, throws the error of a damaged file, or of a
    /// folder that couldn't be listed.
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
