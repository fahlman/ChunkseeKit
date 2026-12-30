import Foundation

/// The names in one of a world's folders, and whether the folder could be listed.
struct FolderListing {
    let names: [String]
    /// A missing folder is a complete empty listing. After any other failure, a name's absence doesn't
    /// show that its file is gone.
    let isComplete: Bool

    init(_ folder: URL) {
        do {
            names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
            isComplete = true
        } catch {
            let code = (error as? CocoaError)?.code
            names = []
            isComplete = code == .fileReadNoSuchFile || code == .fileNoSuchFile
        }
    }
}
