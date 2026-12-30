import Foundation

/// A file the game replaces as a whole on each save, keeping the previous save beside it as `<name>_old`:
/// `level.dat` and player files. When the current file is missing or damaged, the game reads the older
/// one (`LevelStorageAccess.getUnfixedDataTagWithFallback`, `PlayerDataStorage.load`).
enum BackedUpFile {
    private static func backup(of url: URL) -> URL {
        url.deletingLastPathComponent().appendingPathComponent(url.lastPathComponent + "_old")
    }

    /// Whether either copy exists, readable or not.
    static func exists(_ url: URL) -> Bool {
        [url, backup(of: url)].contains { FileManager.default.fileExists(atPath: $0.path) }
    }

    /// The first copy that `contents` accepts, and when that copy was written. `contents` throws for one
    /// that decodes but can't be what the file should hold, so a damaged copy never hides a good one.
    /// Returns `nil` when neither copy exists. When none is usable, throws the first one's error.
    static func read<Contents>(_ url: URL, as contents: (NBT) throws -> Contents) throws
        -> (contents: Contents, lastSaved: Date?)? {
        var failure: (any Error)?
        for file in [url, backup(of: url)] where FileManager.default.fileExists(atPath: file.path) {
            do {
                let value = try contents(NBT.read(contentsOf: file))
                let attributes = try? FileManager.default.attributesOfItem(atPath: file.path)
                return (value, attributes?[.modificationDate] as? Date)
            } catch {
                if failure == nil { failure = error }
            }
        }
        if let failure { throw failure }
        return nil
    }
}
