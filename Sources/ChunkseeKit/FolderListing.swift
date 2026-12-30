import Foundation

/// The names in one of a world's folders, and whether the folder could be listed.
struct FolderListing {
    let names: [String]
    /// Why the folder couldn't be listed. A missing folder is no failure but an empty listing. After any other,
    /// a name's absence doesn't show that its file is gone.
    let failure: (any Error)?
    var isComplete: Bool { failure == nil }

    init(_ folder: URL) {
        do {
            names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
            failure = nil
        } catch {
            names = []
            failure = folder.isMissing ? nil : error
        }
    }
}

extension URL {
    /// Whether it's certain that there is nothing at this path. A path that may not be searched, a link whose
    /// target is gone and a file in a folder's place are in the way of something, so they aren't missing.
    /// `FileManager.fileExists` can't tell these apart.
    var isMissing: Bool {
        var info = stat()
        guard lstat(path, &info) != 0, errno == ENOENT else { return false }
        // The path itself isn't there. Its folder may be a link whose target is gone.
        let folder = deletingLastPathComponent()
        return stat(folder.path, &info) == 0 || folder.isMissing
    }
}
