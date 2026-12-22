import Foundation
import ChunkseeKit
import ChunkseeIndex

/// Commands that search containers, players, signs and books.

func findCommand(_ world: World, _ arguments: Arguments) throws {
        let query = SearchQuery(phrase: arguments.text(1))
        func matches(_ item: ItemStack) -> Bool {
            query.matches(item.id) || (item.customName.map(query.matches) ?? false)
        }
        func summary(_ items: [ItemStack]) -> String {
            let totals = ItemTotals(in: items, matching: matches) {
                $0.customName.map { "\"\($0)\"" } ?? $0.id
            }
            return totals.quantities.sorted { $0.key < $1.key }.map { "\($0.value) \($0.key)" }.joined(separator: ", ")
        }
        for player in world.players() {
            for (label, items) in [("inventory", player.searchableInventory), ("ender chest", player.enderChest)] {
                let found = summary(items)
                if !found.isEmpty { print("player \(PlayerInfo.shortIdentifier(for: player.uuid)) \(label): \(found)") }
            }
        }
        let dims = arguments.dimensions(2, in: world)
        var total = 0
        var discovery = RegionDiscovery()
        for dim in dims {
            for region in searchRegions(in: dim, discovery: &discovery) {
                let containers = discovery.records(x: region.x, z: region.z, in: dim) {
                    try dim.containers(regionX: region.x, regionZ: region.z)
                }
                for container in containers ?? [] {
                    let found = summary(container.items)
                    guard !found.isEmpty else { continue }
                    total += 1
                    let name = container.customName.map { " \"\($0)\"" } ?? ""
                    print("\(dim.id) \(container.kind)\(name) at (\(container.x), \(container.y), \(container.z)): \(found)")
                }
            }
        }
        print("\(total) containers")
        try discovery.finish()
}

func textCommand(_ world: World, _ arguments: Arguments) throws {
        let query = SearchQuery(phrase: arguments.text(1))
        func books(_ items: [ItemStack]) -> [String] {
            items.flatMap(\.allItems).compactMap { item in
                guard let book = item.book else { return nil }
                guard query.matches(book.searchText) else { return nil }
                return book.title.map { "\"\($0)\" by \(book.author ?? "?")" } ?? "book and quill"
            }
        }
        for player in world.players() {
            for book in books(player.searchableInventory + player.enderChest) {
                print("player \(PlayerInfo.shortIdentifier(for: player.uuid)): \(book)")
            }
        }
        let dims = arguments.dimensions(2, in: world)
        var total = 0
        var discovery = RegionDiscovery()
        for dim in dims {
            for region in searchRegions(in: dim, discovery: &discovery) {
                guard let contents = discovery.records(x: region.x, z: region.z, in: dim, {
                    try dim.contents(regionX: region.x, regionZ: region.z)
                }) else { continue }
                for sign in contents.signs {
                    let lines = sign.searchLines
                    guard query.matches(lines.joined(separator: " ")) else { continue }
                    total += 1
                    print("\(dim.id) \(sign.kind) at (\(sign.x), \(sign.y), \(sign.z)): \(lines.joined(separator: " / "))")
                }
                for container in contents.containers {
                    for book in books(container.items) {
                        total += 1
                        print("\(dim.id) \(container.kind) at (\(container.x), \(container.y), \(container.z)): \(book)")
                    }
                }
            }
        }
        print("\(total) matches")
        try discovery.finish()
}
