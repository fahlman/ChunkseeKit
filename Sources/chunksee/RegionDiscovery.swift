import Foundation
import ChunkseeKit

/// Keeps what a command can read, while collecting the folders and region files it can't for the
/// command's final error.
struct RegionDiscovery {
    private var problems: [String] = []

    mutating func files(in dimension: ChunkseeKit.Dimension, folder: ChunkseeKit.Dimension.Folder = .terrain) -> [(x: Int, z: Int, url: URL)]? {
        let listing = dimension.readRegionFiles(folder)
        guard listing.isComplete else {
            addUnlisted(dimension.directory(folder))
            return nil
        }
        return listing.files
    }

    mutating func portals(in dimension: ChunkseeKit.Dimension) throws -> [NetherPortal]? {
        do { return try dimension.netherPortals() }
        catch let error as CocoaError where error.code == .fileReadUnknown && error.filePath == dimension.poiDirectory.path {
            addUnlisted(dimension.poiDirectory)
            return nil
        }
    }

    /// One region's records, or nil when a file of that region can't be opened.
    mutating func records<Records>(x: Int, z: Int, in dimension: ChunkseeKit.Dimension,
                                   _ read: () throws -> Records) -> Records? {
        records(from: Result(catching: read), x: x, z: z, in: dimension)
    }

    /// The same for a region that was already read, such as in a task.
    mutating func records<Records>(from result: Result<Records, any Error>, x: Int, z: Int,
                                   in dimension: ChunkseeKit.Dimension) -> Records? {
        switch result {
        case .success(let records): return records
        case .failure(let error):
            problems.append("could not read region \(x), \(z) of \(dimension.id): \(error)")
            return nil
        }
    }

    func finish() throws {
        if !problems.isEmpty { throw Failure(problems: problems) }
    }

    private mutating func addUnlisted(_ folder: URL) {
        problems.append("could not list region folder: \(folder.path)")
    }

    private struct Failure: Error, CustomStringConvertible {
        let problems: [String]
        var description: String { problems.joined(separator: "\n") }
    }
}
