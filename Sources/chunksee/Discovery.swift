import Foundation
import ChunkseeKit

/// One region file from a folder's listing.
struct ListedRegion: Sendable {
    let position: RegionPosition
    let folder: ChunkseeKit.Dimension.Folder
    let url: URL
    /// The dimension, folder and file, such as `minecraft:overworld region/r.0.0.mca`.
    let name: String
}

/// Keeps what a command can read, while collecting the folders and files it can't for the command's
/// final error.
struct Discovery {
    private var problems: [String] = []

    mutating func files(in dimension: ChunkseeKit.Dimension, folder: ChunkseeKit.Dimension.Folder = .terrain) -> [ListedRegion]? {
        let listing = dimension.readRegionFiles(folder)
        guard listing.isComplete else {
            addUnlisted(dimension.directory(folder))
            return nil
        }
        return listing.files.compactMap { x, z, url in
            let region = ListedRegion(position: RegionPosition(x: x, z: z), folder: folder, url: url,
                                      name: "\(dimension.id) \(dimension.directory(folder).lastPathComponent)/\(url.lastPathComponent)")
            // Minecraft makes the name from the coordinates, so it never opens `r.01.0.mca`. Reading that
            // file as well as `r.1.0.mca` would count one region twice.
            guard url.lastPathComponent == dimension.regionURL(folder, at: region.position).lastPathComponent else {
                addUnread(region, "Minecraft doesn't use this file name")
                return nil
            }
            return region
        }
    }

    /// The files that can hold items, text or mobs. Older worlds keep all of them in terrain files,
    /// newer ones keep entities apart. Each file is read alone, so a damaged one can't hide the other's.
    mutating func contentFiles(in dimension: ChunkseeKit.Dimension) -> [ListedRegion] {
        let terrain = files(in: dimension) ?? [], entities = files(in: dimension, folder: .entities) ?? []
        // Sorting keeps equal elements in order, so a region's terrain comes before its entities.
        return (terrain + entities).sorted { ($0.position.x, $0.position.z) < ($1.position.x, $1.position.z) }
    }

    mutating func portals(in dimension: ChunkseeKit.Dimension) throws -> [NetherPortal]? {
        do { return try dimension.netherPortals() }
        catch let error as CocoaError where error.code == .fileReadUnknown && error.filePath == dimension.poiDirectory.path {
            addUnlisted(dimension.poiDirectory)
            return nil
        }
    }

    /// One file's records, or nil when it can't be opened. This opens the listed file itself: looking it
    /// up again by its coordinates would take a file that can't be opened for an empty region.
    mutating func records<Records>(in region: ListedRegion, _ read: (RegionFile) throws -> Records) -> Records? {
        records(from: Result { try read(RegionFile(contentsOf: region.url)) }, in: region)
    }

    /// The same for a file that was already read, such as in a task.
    mutating func records<Records>(from result: Result<Records, any Error>, in region: ListedRegion) -> Records? {
        switch result {
        case .success(let records): return records
        case .failure(let error):
            addUnread(region, "\(error)")
            return nil
        }
    }

    mutating func players(in world: World) -> [PlayerInfo] {
        let read = world.readPlayers()
        if !read.isListingComplete { addUnlistedPlayers(of: world) }
        // A player from level.dat is only in doubt because of the folder, which is already reported.
        let unread = read.unresolvedIDs.subtracting(read.isListingComplete ? [] : read.players.map(\.uuid))
        problems += unread.map { "could not read player \($0.uuidString.lowercased())" }.sorted()
        return read.players
    }

    /// How many players have a file, or nil when their folder can't be listed.
    mutating func playerFileCount(in world: World) -> Int? {
        let listing = world.readPlayerUUIDs()
        if !listing.isComplete { addUnlistedPlayers(of: world) }
        return listing.isComplete ? listing.uuids.count : nil
    }

    mutating func maps(in world: World) -> [MapItem] {
        let read = world.readMapItems()
        if !read.isListingComplete { problems.append("could not list every map folder of \(world.url.path)") }
        let unread = read.unresolvedIDs.subtracting(read.isListingComplete ? [] : read.maps.map(\.id))
        problems += unread.sorted().map { "could not read map \($0)" }
        return read.maps
    }

    func finish() throws {
        if !problems.isEmpty { throw Failure(problems: problems) }
    }

    private mutating func addUnlistedPlayers(of world: World) {
        problems.append("could not list player folder: \(world.playerDataDirectory.path)")
    }

    private mutating func addUnlisted(_ folder: URL) {
        problems.append("could not list region folder: \(folder.path)")
    }

    private mutating func addUnread(_ region: ListedRegion, _ reason: String) {
        problems.append("could not read \(region.name): \(reason)")
    }

    private struct Failure: Error, CustomStringConvertible {
        let problems: [String]
        var description: String { problems.joined(separator: "\n") }
    }
}
