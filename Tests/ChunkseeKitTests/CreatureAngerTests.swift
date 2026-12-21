@testable import ChunkseeKit
import ChunkseeKitTestSupport
import Foundation
import Testing

/// Facts read from any mob whose save has them: sound type, baby state and anger. Every sample goes
/// through a saved region file, so the type ID never decides.
@Suite struct CreatureAngerTests {
    private let target = UUID(uuidString: "06D119DA-BC79-410F-8F7B-062CE442A86D")!

    private func read(_ samples: [[String: NBT]]) throws -> [Creature] {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let dimension = Dimension(id: "example:world", url: root)
        let mobs = samples.enumerated().map { index, fields in
            Fixtures.mob(["id": .string("future:mob_\(index)"), "Pos": .list([.double(1), .double(64), .double(2)])]
                .merging(fields) { _, new in new })
        }
        let chunk = NBT.compound(["DataVersion": .int(5023), "Position": .intArray([0, 0]), "Entities": .list(mobs)])
        try Fixtures.write(try Fixtures.region([.init(localX: 0, localZ: 0, nbt: chunk)]), to: dimension.regionURL(.entities, x: 0, z: 0))
        let creatures = try dimension.creatures(regionX: 0, regionZ: 0)
        try #require(creatures.count == samples.count)
        return creatures
    }

    @Test func angerHoldsOnlyUntilItsSavedEnd() throws {
        let creatures = try read([
            ["anger_end_time": .long(1000), "angry_at": Fixtures.uuidInts(target)],
            ["anger_end_time": .long(-1)],
            ["anger_end_time": .long(0), "angry_at": Fixtures.uuidInts(target)],
            ["AngerTime": .int(300), "AngryAt": Fixtures.uuidInts(target)],
            ["AngerTime": .int(0)],
            // The newer field decides, as when the game loads a mob holding both.
            ["anger_end_time": .long(1000), "AngerTime": .int(300)],
            [:],
        ])
        #expect(creatures[0].anger == CreatureAnger(duration: .until(gameTime: 1000), target: target))
        #expect(creatures[3].anger == CreatureAnger(duration: .remaining(ticks: 300), target: target))
        let expected: [(before: Bool?, atEnd: Bool?)] = [
            (true, false), (false, false), (false, false), (true, true), (false, false), (true, false), (nil, nil),
        ]
        for (creature, expected) in zip(creatures, expected) {
            #expect(creature.anger?.isAngry(atGameTime: 999) == expected.before, "\(creature.id)")
            #expect(creature.anger?.isAngry(atGameTime: 1000) == expected.atEnd, "\(creature.id)")
        }
        // A world whose clock was turned back below zero can't revive a mob that isn't angry.
        #expect(creatures[1].anger?.isAngry(atGameTime: -100) == false)
    }

    @Test func ageOrBabyFlagDecidesWithoutASpeciesList() throws {
        let samples: [([String: NBT], Bool?)] = [
            (["Age": .int(-24000)], true), (["Age": .int(-1)], true), (["Age": .int(0)], false), (["Age": .int(6000)], false),
            (["IsBaby": .byte(1)], true), (["IsBaby": .byte(0)], false), ([:], nil), (["Age": .string("young")], nil),
        ]
        #expect(try read(samples.map(\.0)).map(\.isBaby) == samples.map(\.1))
    }

    @Test func soundTypeIsRetainedIncludingOnesAPackAdds() throws {
        let samples: [([String: NBT], String?)] = [
            (["sound_variant": .string("minecraft:grumpy")], "minecraft:grumpy"), (["sound_variant": .string("classic")], "minecraft:classic"),
            (["sound_variant": .string("example:squeaky")], "example:squeaky"), (["sound_variant": .int(1)], nil), ([:], nil),
        ]
        let creatures = try read(samples.map(\.0))
        #expect(creatures.map(\.soundVariant) == samples.map(\.1))
        #expect(try PropertyListDecoder().decode([Creature].self, from: PropertyListEncoder().encode(creatures)) == creatures)
    }
}
