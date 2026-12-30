@testable import ChunkseeKit
import ChunkseeKitTestSupport
import Foundation
import Testing

/// Facts read from any mob whose save has them: sound type, baby state and anger. Every sample goes
/// through a saved region file, so the type ID never decides.
@Suite struct CreatureAngerTests {
    private let target = UUID(uuidString: "06D119DA-BC79-410F-8F7B-062CE442A86D")!

    private func withSavedMobs<Result>(_ samples: [[String: NBT]], read: (ChunkseeKit.Dimension) throws -> Result) throws -> Result {
        let root = try Fixtures.tempDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let dimension = Dimension(id: "example:world", url: root)
        let mobs = samples.enumerated().map { index, fields in
            Fixtures.mob(["id": .string("future:mob_\(index)"), "Pos": .list([.double(1), .double(64), .double(2)])]
                .merging(fields) { _, new in new })
        }
        let chunk = NBT.compound(["DataVersion": .int(5023), "Position": .intArray([0, 0]), "Entities": .list(mobs)])
        try Fixtures.write(try Fixtures.region([.init(localX: 0, localZ: 0, nbt: chunk)]), to: dimension.regionURL(.entities, x: 0, z: 0))
        return try read(dimension)
    }

    private func read(_ samples: [[String: NBT]]) throws -> [Creature] {
        let creatures = try withSavedMobs(samples) { try $0.creatures(regionX: 0, regionZ: 0) }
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

    /// What AgeableMob.addAdditionalSaveData writes.
    private func aged(_ age: Int32, babyFlag: Int8? = nil) -> [String: NBT] {
        var fields: [String: NBT] = ["Age": .int(age), "ForcedAge": .int(0), "AgeLocked": .byte(0)]
        fields["IsBaby"] = babyFlag.map(NBT.byte)
        return fields
    }

    @Test func ageOrBabyFlagDecidesWithoutASpeciesList() throws {
        let samples: [([String: NBT], Bool?)] = [
            (aged(-24000), true), (aged(-1), true), (aged(0), false), (aged(6000), false),
            (["IsBaby": .byte(1)], true), (["IsBaby": .byte(0)], false), ([:], nil),
            (["Age": .string("young"), "ForcedAge": .int(0)], nil),
            // An age that counts decides. Without one, or with one that can't be read, the flag does.
            (aged(-1, babyFlag: 0), true), (aged(0, babyFlag: 1), false),
            (["ForcedAge": .int(0), "IsBaby": .byte(1)], true), (["ForcedAge": .int(0), "IsBaby": .byte(0)], false),
            (["Age": .string("young"), "ForcedAge": .int(0), "IsBaby": .byte(1)], true),
            (["Age": .int(0), "IsBaby": .byte(1)], true), (["ForcedAge": .int(0)], nil),
            // A tadpole's own count, as Tadpole.addAdditionalSaveData writes it: it's no baby frog or grown tadpole.
            (["Age": .int(0), "AgeLocked": .byte(0)], nil), (["Age": .int(23999), "AgeLocked": .byte(1)], nil),
        ]
        #expect(try read(samples.map(\.0)).map(\.isBaby) == samples.map(\.1))
    }

    /// Region facts are what an app keeps between launches.
    @Test func babyStateAndAngerSurviveAScanAndReopening() throws {
        let samples: [(fields: [String: NBT], isBaby: Bool?, anger: CreatureAnger?)] = [
            (aged(-1).merging(["anger_end_time": .long(1000), "angry_at": Fixtures.uuidInts(target)]) { $1 }, true,
             CreatureAnger(duration: .until(gameTime: 1000), target: target)),
            (["IsBaby": .byte(0), "AngerTime": .int(300), "AngryAt": Fixtures.uuidInts(target)], false,
             CreatureAnger(duration: .remaining(ticks: 300), target: target)),
            (["ForcedAge": .int(0), "IsBaby": .byte(1)], true, nil), (["ForcedAge": .int(0), "IsBaby": .byte(0)], false, nil),
            (["Age": .int(0), "AgeLocked": .byte(0)], nil, nil), // A tadpole.
        ]
        let scanned = try withSavedMobs(samples.map(\.fields)) { try $0.scan(region: RegionPosition(x: 0, z: 0)) }
        let reopened = try PropertyListDecoder().decode(RegionFacts.self, from: PropertyListEncoder().encode(scanned))
        #expect(reopened.creatures == scanned.creatures)
        #expect(reopened.creatures.map(\.isBaby) == samples.map(\.isBaby))
        #expect(reopened.creatures.map(\.anger) == samples.map(\.anger))
    }

    /// Code that passes the initializer around, not only code that calls it, keeps compiling.
    @Test func makingACreatureIsStillTheSameFunction() {
        let make: (String, Double, Double, Double, String?, UUID?, Villager?, Double?, MaximumHealthInputs?, Bool?,
                   CreatureAppearance?, String?, [String: ItemStack]?, UUID?) -> Creature
            = Creature.init(id:x:y:z:customName:owner:villager:health:healthInputs:sittingOrder:appearance:collarColor:equipment:uuid:)
        let made = make("minecraft:wolf", 1, 64, 2, nil, target, nil, 8, nil, true, nil, "red", nil, target)
        #expect(made == Creature(id: "minecraft:wolf", x: 1, y: 64, z: 2, owner: target, health: 8, sittingOrder: true,
                                 collarColor: "red", uuid: target))
        #expect(made.soundVariant == nil && made.isBaby == nil && made.anger == nil)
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
