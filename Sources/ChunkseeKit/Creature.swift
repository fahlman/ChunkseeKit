import Foundation

/// A living mob from an entity chunk (`entities/` region files): its kind, position, name, owner
/// and, for villagers, their profession and trades.
public struct Creature: Sendable, Equatable, Codable {
    /// Entity id, e.g. `minecraft:wolf`.
    public var id: String
    public var x: Double
    public var y: Double
    public var z: Double
    /// A name given with a name tag, as plain text without formatting codes.
    public var customName: String?
    /// The player who tamed it.
    public var owner: UUID?
    public var villager: Villager?
    /// Saved current health in half-hearts; nil when unavailable, including older cached records.
    public var health: Double?
    /// Saved inputs for maximum health; resolve with the current game definitions.
    /// nil means the saved inputs cannot establish a maximum.
    public var healthInputs: MaximumHealthInputs?
    /// The saved sitting command for a pet wolf, cat or parrot, rather than its current pose.
    public var sittingOrder: Bool?
    /// Readable appearance facts, including coat/pattern, markings, colors and genes.
    public var appearance: CreatureAppearance?
    /// A saved collar dye name such as `orange`; owned wolves/cats default to red when omitted.
    public var collarColor: String?
    /// Equipped items by slot; the derived `storage` key represents an attached chest.
    /// Empty when saved empty or omitted by the mob's save format; nil when unavailable.
    public var equipment: [String: ItemStack]?
    /// The individual entity's stable identity, retained across movement and shared positions.
    public var uuid: UUID?
    /// The kind of sounds it makes, e.g. `minecraft:grumpy`, for mobs that save one.
    public var soundVariant: String?
    /// Whether it's a baby; nil for a mob that never is one, or doesn't save it.
    public var isBaby: Bool?
    /// Saved anger, for mobs such as wolves and bees that keep a grudge; nil for others.
    public var anger: CreatureAnger?

    public init(id: String, x: Double, y: Double, z: Double, customName: String? = nil, owner: UUID? = nil, villager: Villager? = nil, health: Double? = nil, healthInputs: MaximumHealthInputs? = nil, sittingOrder: Bool? = nil, appearance: CreatureAppearance? = nil, collarColor: String? = nil, equipment: [String: ItemStack]? = nil, uuid: UUID? = nil) {
        self.id = id
        self.x = x
        self.y = y
        self.z = z
        self.customName = customName
        self.owner = owner
        self.villager = villager
        self.health = health
        self.healthInputs = healthInputs
        self.sittingOrder = sittingOrder
        self.appearance = appearance
        self.collarColor = collarColor
        self.equipment = equipment
        self.uuid = uuid
    }

    /// Reads Minecraft's saved mob format, including new and modded type IDs.
    /// Health and the type's name alone do not establish that the saved record is a mob.
    /// With no file version, names receive the game's oldest-save upgrades. For current data,
    /// pass its containing entity-chunk or player-file DataVersion to the versioned initializer.
    public init?(_ nbt: NBT) {
        self.init(nbt, dataVersion: nil)
    }

    /// The saved mob format establishes membership independently of the game's version.
    /// The version selects saved-name upgrades, not a type list or health-default catalog.
    public init?(_ nbt: NBT, dataVersion: Int?) {
        self.init(normalized: NormalizedEntity(nbt, dataVersion: dataVersion))
    }

    init?(normalized entity: NormalizedEntity) {
        let nbt = entity.nbt
        guard let savedID = nbt["id"]?.string, let identifier = Identifier(savedID),
              !identifier.path.isEmpty,
              let pos = nbt["Pos"]?.list?.compactMap(\.double), pos.count == 3 else { return nil }
        // Mob.addAdditionalSaveData always writes these three booleans, even when false.
        // Unlike Health or Owner, they identify the mob record written by the game. Reading
        // that format admits new IDs without maintaining a creature list. See Scripts/EntityTypes.
        guard ["CanPickUpLoot", "PersistenceRequired", "LeftHanded"].allSatisfy({
            nbt[$0]?.compoundBoolean != nil
        }) else { return nil }
        let id = identifier.description
        self.init(id: id, x: pos[0], y: pos[1], z: pos[2],
                  customName: nbt["CustomName"].flatMap(TextComponent.plainText)
                      .map { $0.trimmingCharacters(in: .whitespaces) }.flatMap { $0.isEmpty ? nil : $0 },
                  owner: nbt["Owner"]?.uuid ?? nbt["OwnerUUID"]?.uuid,
                  villager: Villager(nbt, entityID: id), health: nbt["Health"]?.double)
        let isTamed: Bool? = owner != nil ? true : (nbt["Owner"] == nil && nbt["OwnerUUID"] == nil ? false : nil)
        uuid = nbt.uuid
        soundVariant = nbt["sound_variant"]?.string.flatMap(Identifier.init)?.description
        // AgeableMob counts up from a negative Age and saves ForcedAge beside it. An Age alone is another count,
        // such as a tadpole's, which runs from 0 until it's a frog. Zombies, piglins and zoglins save a flag.
        let age = nbt["ForcedAge"] == nil ? nil : nbt["Age"]?.compoundInt
        isBaby = age.map { $0 < 0 } ?? nbt["IsBaby"]?.compoundBoolean
        anger = CreatureAnger(nbt)
        if owner != nil { sittingOrder = CreatureData.sittingOrder(nbt, species: id) }
        appearance = CreatureData.appearance(nbt, species: id, villager: villager)
        collarColor = CreatureData.collarColor(nbt, species: id, isOwned: owner != nil)
        let savedEquipment = EntityEquipment.creature(nbt)
        equipment = CreatureData.equipment(nbt, saved: savedEquipment)
        healthInputs = EntityHealth.creatureInputs(nbt, species: id, isTamed: isTamed, equipment: savedEquipment)
    }

    /// Maximum health in half-hearts, resolved from saved inputs and current definitions.
    public func maximumHealth(enchantments: [String: EnchantmentDefinition]) -> Double? {
        healthInputs?.maximum(enchantments: enchantments)
    }

    /// Living mobs among an entity chunk's entities, including all nested passengers.
    /// Each mob keeps its own saved position and the chunk's data version.
    public static func creatures(inEntityChunk nbt: NBT) -> [Creature] {
        creatures(in: NormalizedEntities(nbt))
    }

    static func creatures(in entities: [NBT], dataVersion: Int?) -> [Creature] {
        creatures(in: NormalizedEntities(entities, dataVersion: dataVersion))
    }

    static func creatures(in entities: NormalizedEntities) -> [Creature] {
        entities.records.compactMap { Creature(normalized: $0) }
    }
}

/// The grudge a mob such as a wolf, bee or enderman saves (the game's NeutralMob).
public struct CreatureAnger: Sendable, Equatable, Codable {
    public enum Duration: Sendable, Equatable, Codable {
        /// The world's game time when it ends. Zero or less means there is none.
        case until(gameTime: Int)
        /// Game ticks left, as older games saved it. They pass only while the mob is loaded.
        case remaining(ticks: Int)
    }

    public var duration: Duration
    /// What it was last angry at. This can outlast the anger, and may no longer be in the world.
    public var target: UUID?

    public init(duration: Duration, target: UUID? = nil) {
        self.duration = duration
        self.target = target
    }

    init?(_ nbt: NBT) {
        if let end = nbt["anger_end_time"]?.compoundLong {
            duration = .until(gameTime: Int(end))
        } else if let ticks = nbt["AngerTime"]?.compoundInt {
            duration = .remaining(ticks: Int(ticks))
        } else {
            return nil
        }
        target = nbt["angry_at"]?.uuid ?? nbt["AngryAt"]?.uuid
    }

    /// Whether the anger still holds at a game time, such as `LevelInfo.time`.
    public func isAngry(atGameTime time: Int) -> Bool {
        switch duration {
        case .until(let end): end > 0 && end > time
        case .remaining(let ticks): ticks > 0
        }
    }
}

/// A villager's (or wandering trader's) profession and trades.
public struct Villager: Sendable, Equatable, Codable {
    /// Readable saved profession or the game's default. A readable custom ID is retained
    /// without asserting that the user's game registers it. Whole-record zombie defaults
    /// have no knowable profession. Assigning a field replaces saved provenance with explicit values.
    public var profession: String? {
        get { dataValues.profession }
        set { dataValues.profession = newValue }
    }
    /// Whether the interpreted profession is Minecraft's explicit `none` category.
    /// Unavailable values remain unknown. Nitwits have a distinct category and return false;
    /// this does not determine whether a villager can work or trade.
    public var isUnemployed: Bool? {
        professionID.map { $0.namespace == "minecraft" && $0.path == "none" }
    }
    /// Whether saved offers or the profession's runtime definitions establish potential trading.
    /// Readable offers win, including custom/edited villagers. Saved empty offers return false;
    /// unreadable recipes or older cached offer state remain unknown. Only uninitialized offers let the saved
    /// level select its code-linked trade set, with the game's minimum level of one. No link returns false;
    /// missing code, level or definitions returns nil. The caller retains one resource snapshot.
    /// This does not roll offers or evaluate merchant conditions, age, sleep or sold-out status.
    public func supportsTrading(using definitions: TradingDefinitions?) -> Bool? {
        if !trades.isEmpty { return true }
        switch offerState {
        case .complete: return false
        case .uninitialized: break
        case .incomplete, nil: return nil
        }
        guard let id = professionID?.description,
              let sets = GeneratedTradingFacts.professions[id], let level else { return nil }
        guard let set = sets[max(GeneratedTradingFacts.minimumLevel, level)] else { return false }
        return definitions?.tradeSets[set]
    }
    /// The game's interpreted level, using its numeric conversion, minimum and read fallback.
    public var level: Int? {
        get { dataValues.level }
        set { dataValues.level = newValue }
    }
    /// Readable saved biome style or the game's default, e.g. `minecraft:desert`.
    /// A readable custom ID remains visible without asserting its runtime registration.
    public var type: String? {
        get { dataValues.type }
        set { dataValues.type = newValue }
    }
    /// Original field evidence. Nil for older archives or explicitly edited projections;
    /// a present value whose `value` is nil records a genuinely absent saved field.
    public var savedData: VillagerSavedData? {
        if case .saved(let value, _) = dataSource { value } else { nil }
    }
    /// Readable saved recipes, including the readable portion of an incomplete list.
    public var trades: [Trade]
    /// The game's initialized-list state and Kit's recipe readability. Nil in older standalone
    /// Codable records, which cannot establish whether an empty array was saved or uninitialized.
    public var offerState: OfferState?

    private enum DataSource: Sendable, Equatable {
        case saved(VillagerSavedData, VillagerDataValues)
        case explicit(VillagerDataValues)

        init(_ input: VillagerSavedData) {
            // Saved inputs are immutable. Compute their projection once, so drawing labels
            // never parses NBT or identifier syntax again. Editing discards this provenance.
            self = .saved(input, input.interpreted)
        }
    }
    private var dataSource: DataSource
    private var dataValues: VillagerDataValues {
        get {
            switch dataSource {
            case .saved(_, let value): value
            case .explicit(let value): value
            }
        }
        set { dataSource = .explicit(newValue) }
    }

    public enum OfferState: String, Sendable, Codable {
        /// Offers was absent or not a compound; the game may initialize current definitions.
        case uninitialized
        /// Every retained recipe supplied readable trade items, including a known empty list.
        case complete
        /// At least one list entry could not be read by Kit; other recipes are retained.
        case incomplete
    }

    private var professionID: Identifier? {
        guard let profession, let id = Identifier(profession), !id.path.isEmpty else { return nil }
        return id
    }

    public init?(_ nbt: NBT) {
        self.init(nbt, entityID: nbt["id"]?.string.flatMap(Identifier.init)?.description)
    }

    init?(_ nbt: NBT, entityID: String?) {
        let data = nbt["VillagerData"]
        let offers = nbt["Offers"]
        let saved = VillagerSavedData(entityID: entityID, value: data)
        guard data != nil || offers != nil || saved.hasKnownReader else { return nil }
        dataSource = DataSource(saved)
        let recipes = offers?["Recipes"]?.list
        let trades = (recipes ?? []).compactMap(Trade.init)
        if offers?.compound == nil {
            // TagValueInput.read uses codec partial values. A non-compound Offers has
            // no partial value, so AbstractVillager initializes it just like an absent field.
            offerState = .uninitialized
        } else {
            // Missing Recipes defaults to empty; a non-list Recipes decodes to an empty
            // partial list. Unreadable individual entries stay unknown to Kit's Trade reader.
            offerState = recipes == nil || recipes?.count == trades.count ? .complete : .incomplete
        }
        self.trades = trades
    }

    private enum CodingKeys: String, CodingKey {
        case savedData, profession, type, level, trades, offerState
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        if let saved = try values.decodeIfPresent(VillagerSavedData.self, forKey: .savedData) {
            dataSource = DataSource(saved)
        } else {
            // Older archives contain projections, not proof that an omitted field was absent
            // in the original save. Keep their known values without manufacturing defaults.
            dataSource = .explicit(.init(
                profession: try values.decodeIfPresent(String.self, forKey: .profession),
                type: try values.decodeIfPresent(String.self, forKey: .type),
                level: try values.decodeIfPresent(Int.self, forKey: .level)))
        }
        trades = try values.decode([Trade].self, forKey: .trades)
        offerState = try values.decodeIfPresent(OfferState.self, forKey: .offerState)
    }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        if let savedData {
            try values.encode(savedData, forKey: .savedData)
        } else {
            try values.encodeIfPresent(profession, forKey: .profession)
            try values.encodeIfPresent(type, forKey: .type)
            try values.encodeIfPresent(level, forKey: .level)
        }
        try values.encode(trades, forKey: .trades)
        try values.encodeIfPresent(offerState, forKey: .offerState)
    }
}

/// One trade a villager offers.
public struct Trade: Sendable, Equatable, Codable {
    public var buy: ItemStack
    /// A second item some trades also ask for.
    public var buyB: ItemStack?
    public var sell: ItemStack
    public var uses: Int
    public var maxUses: Int

    public init?(_ nbt: NBT) {
        guard let buy = nbt["buy"].flatMap(ItemStack.init), let sell = nbt["sell"].flatMap(ItemStack.init) else { return nil }
        self.buy = buy
        buyB = nbt["buyB"].flatMap(ItemStack.init)
        self.sell = sell
        uses = nbt["uses"]?.int ?? 0
        maxUses = nbt["maxUses"]?.int ?? 0
    }

    /// Used up until the villager restocks.
    public var isSoldOut: Bool { maxUses > 0 && uses >= maxUses }
}

extension Dimension {
    /// Living mobs in one chunk's terrain and separate entity file, preserving each saved version.
    /// Unlike constructing creatures from raw `entities`, this retains the DataVersion context.
    public func creatures(chunkX: Int, chunkZ: Int) throws -> [Creature] {
        try entityChunks(x: chunkX, z: chunkZ).flatMap {
            Creature.creatures(inEntityChunk: $0)
        }
    }

    /// Living mobs in one region's older embedded records and separate entity file.
    public func creatures(regionX: Int, regionZ: Int) throws -> [Creature] {
        try [Folder.terrain, .entities].flatMap { folder in
            try region(folder, x: regionX, z: regionZ)?.creatures(from: folder) ?? []
        }
    }
}

extension RegionFile {
    /// Living mobs in this one file, read the way `folder` saves them: older worlds keep mobs in
    /// terrain files, newer ones in entity files. A caller that reads the two files separately keeps
    /// what one holds when the other can't be opened.
    public func creatures(from folder: Dimension.Folder) throws -> [Creature] {
        var result: [Creature] = []
        switch folder {
        case .terrain:
            try forEachChunk(skipping: Chunk.keysNotNeededForEmbeddedEntities) { _, _, nbt in
                result += Creature.creatures(in: ChunkRecords(nbt, needs: .creatures).entities)
            }
        case .entities:
            try forEachChunk { _, _, nbt in result += Creature.creatures(inEntityChunk: nbt) }
        case .pointsOfInterest: break
        }
        return result
    }
}
