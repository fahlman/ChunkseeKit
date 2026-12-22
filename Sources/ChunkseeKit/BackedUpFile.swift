import Foundation

/// A file the game replaces as a whole on each save, keeping the previous save beside it as `<name>_old`:
/// `level.dat` and player files. When the current file is missing or damaged, the game reads the older
/// one (`LevelStorageAccess.getUnfixedDataTagWithFallback`, `PlayerDataStorage.load`).
struct BackedUpFile {
    let nbt: NBT
    /// When the copy that was read was written.
    let lastSaved: Date?

    private static func backup(of url: URL) -> URL {
        url.deletingLastPathComponent().appendingPathComponent(url.lastPathComponent + "_old")
    }

    /// Whether either copy exists, readable or not.
    static func exists(_ url: URL) -> Bool {
        [url, backup(of: url)].contains { FileManager.default.fileExists(atPath: $0.path) }
    }

    /// Returns `nil` when neither copy exists. When none can be read, throws the first one's error.
    static func read(_ url: URL) throws -> BackedUpFile? {
        var failure: (any Error)?
        for file in [url, backup(of: url)] where FileManager.default.fileExists(atPath: file.path) {
            do {
                let nbt = try NBT.read(contentsOf: file)
                let attributes = try? FileManager.default.attributesOfItem(atPath: file.path)
                return BackedUpFile(nbt: nbt, lastSaved: attributes?[.modificationDate] as? Date)
            } catch {
                if failure == nil { failure = error }
            }
        }
        if let failure { throw failure }
        return nil
    }
}
