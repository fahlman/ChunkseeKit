/// One End portal frame block. Twelve in a ring make a portal, which lights once each holds an Eye of Ender.
public struct EndPortalFrame: Sendable, Hashable, Codable {
    static let blockIDs = Identifier.savedSpellings(ofMinecraft: "end_portal_frame")

    public var position: BlockPosition
    public var hasEye: Bool

    public init(position: BlockPosition, hasEye: Bool) {
        self.position = position
        self.hasEye = hasEye
    }
}

/// An End gateway block and where it leads.
public struct EndGateway: Sendable, Hashable, Codable {
    public var position: BlockPosition
    /// Nil when the save holds none, or one that can't be read. So nil doesn't mean the gateway was never used.
    public var exit: BlockPosition?

    public init(position: BlockPosition, exit: BlockPosition?) {
        self.position = position
        self.exit = exit
    }

    static func gateways(in records: ChunkRecords) -> [EndGateway] {
        records.blocks.saved.compactMap { entity in
            guard entity["id"]?.string.flatMap(Identifier.init)?.description == "minecraft:end_gateway",
                  let position = entity.blockEntityPosition else { return nil }
            return EndGateway(position: position,
                              exit: entity["exit_portal"]?.blockPosition ?? entity["ExitPortal"]?.olderBlockPosition)
        }
    }
}

extension Chunk {
    static let endPortalBlockIDs = Identifier.savedSpellings(ofMinecraft: "end_portal")

    /// Every place a block with one of these saved IDs occupies, with its saved state. `position` is the
    /// region-file entry's.
    func blocks(_ ids: Set<String>, at position: ChunkPosition) -> [(position: BlockPosition, state: BlockState)] {
        guard let origin = position.blockOrigin else { return [] }
        var found: [(position: BlockPosition, state: BlockState)] = []
        for section in sections {
            let bottom = section.y.multipliedReportingOverflow(by: 16)
            guard !bottom.overflow, let blocks = section.blockStates else { continue }
            let wanted = blocks.palette.map { ids.contains($0.id) }
            guard wanted.contains(true) else { continue }
            for (index, entry) in blocks.allPaletteIndices().enumerated() where entry < wanted.count && wanted[entry] {
                found.append((BlockPosition(blockX: origin.x + (index & 15), blockY: bottom.partialValue + (index >> 8),
                                            blockZ: origin.z + (index >> 4 & 15)), blocks.palette[entry]))
            }
        }
        return found
    }
}
