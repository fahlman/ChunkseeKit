# Creatures, players and items

Mobs, players, villagers, saved items, maps and statistics. Part of the project's
[repository instructions](../REPO_AGENTS.md): what is written here is still a rule.

`PlayerInfo.shoulderPets` owns the two saved shoulder-entity keys and reuses Creature decoding
with the player's DataVersion. It retains every readable saved mob type, without a species
filter, even without a usable player location. Their
serialized coordinates predate mounting; consumers locate them through the player, including
its dimension and coordinate availability. 26.3 ServerPlayer saves these compounds and places a
released bird at the player, while ShoulderRidingEntity saves then discards the world entity. The app
adoption is tracked separately in #74; this API is in v0.30.0 and entity-region reads remain region-only.
The CLI `creatures` command combines shoulder pets with region records in the selected dimension.
It prints the carrier's checked position and UUID separately from the saved owner, never the stale
mounting position. Player locations use vanilla dimension and coordinate rules without a separate
server-file policy. Unknown values remain unavailable; vanilla's Modded metadata remains. The
server-specific PlayerInfo APIs were removed in v0.31.0, a breaking change documented in README's migration note (fahlman/ChunkseeKit#90).

EntityTraversal owns the iterative parent-before-passenger walk for raw entities, creatures,
entity containers and player root-vehicle mobs. The NBT reader already bounds input nesting;
the walk uses an explicit stack and does not add recursive calls or an arbitrary depth cutoff.
Dimension.entities returns a flat list whose raw compounds retain their Passengers fields.
Clients consuming that list must not traverse the fields a second time.
PlayerInfo.rootVehicleCreatures reads RootVehicle.Entity with the player's DataVersion.
Each mob keeps its own saved position; PlayerInfo.dimension supplies the dimension independently
of player coordinates. RootVehicle.Attach is the immediate vehicle's UUID, not an owner/player.
Unreadable attachment metadata does not discard readable saved mobs. Official 26.3 Entity,
EntityType and ServerPlayer save/load code verifies these rules, including the exclusion of
single-player-carrying root vehicles from entity storage. The CLI combines these facts with
region creatures and shoulder pets; app adoption follows a published library release.

`Creature.health` and `maximumHealth(enchantments:)` use half-hearts. Maximum-health inputs read saved attributes and
permanent modifiers, with omitted bases supplied by the generated DefaultAttributes registry
independently of the save version. The same owner supplies player defaults and the MAX_HEALTH
range. Unowned wolves apply the generated taming-side-effect base after saved attributes; owned
wolves retain the saved base, and an unidentified saved owner stays unavailable. Cube-mob size
sets its generated base before saved attributes, so an explicit saved base wins. The saved Size
integer follows Java narrowing/overflow, then the game's size clamp. Unknown default types remain
unavailable without a saved base; no health fact decides creature membership. The release tool
executes the actual isolated wolf/cube health methods, maps their owning classes through registry
ancestry, and supplies independent AttributeMap outputs. RegionFacts interpretation 29 invalidates
earlier cached health omissions; adopting apps must invalidate derived tile/projection caches.
`Dimension.creatures(chunkX:chunkZ:)` retains the entity chunk's saved version, as the existing
per-region creature read does; raw `entities` remains unchanged.
Health Boost is included once through the permanent saved attribute modifiers. `EntityEquipment`
owns current slots and legacy player/creature equipment reading; `EquipmentHealth` extracts applicable
equipped modifiers and active enchantment IDs/slots for both APIs. Empty/broken items, removed components and wrong-slot modifiers
do not contribute. Unsupported item/effect/active-enchantment defaults leave either maximum
unavailable. ItemStack shares current/wrapped/legacy enchantment parsing while keeping stored
book enchantments separate from equipped effects. EnchantmentDefinition reads health-relevant
effects and optional `maximumLevel` from GameAssets and the world's enabled packs; no
enchantment-ID list remains. Maximum level follows the definition codec's integer 1...255 range;
missing or invalid values do not discard the other readable facts or restrict saved item levels.
This additive API is tracked on #289 for the app's data-derived level suffixes. Old definition Codable
snapshots decode with nil maximum level. Direct
and conditional attribute effects are interpreted through generated codec/class associations.
Unknown formats/functions and missing definitions leave the maximum unavailable; known wrong-slot
effects do not apply. PlayerInfo and Creature
resolve their typed MaximumHealthInputs through one operation with an explicit definition snapshot.
Shoulder/root-vehicle mobs and regional scans retain those same inputs without definitions.
The #357 API removes stored Creature.maxHealth and defaulted definition arguments from
all saved-data readers. RegionScanOptions and its archive no longer contain enchantments.
Region-facts revision 35 rejects old regional archives, so adoption performs one rescan; later
definition changes resolve health without another region read. Unknown saved inputs stay separate
from missing/health-affecting definitions, which can change on a later resolution. A non-compound
current equipment field uses the game's empty-equipment health fallback from
LivingEntity.readAdditionalSaveData and TagValueInput.read; its saved display stays unavailable.
Unreadable older equipment fields remain unknown because their upgrade behavior is unverified.
The base and permanent/equipped modifiers preserve generated defaults, load order, identity replacement and
rounding; malformed saved modifiers can still be replaced before validation. No raw entity NBT,
computed maximum or definition dictionary is retained in MaximumHealthInputs.
This breaking API change needs a minor release before separate app adoption on #357.
Clients explicitly passing an empty snapshot still get nil for active enchantments, including
familiar IDs. Queries use existing pack priority and
invalid-override handling, with 4,096 definitions/64 MiB total/16 MiB per-file bounds. Effect
interpretation is bounded to 64 levels/65,536 steps. No condition or live function is executed. Maximums
use the game's Float precision. Mob appearance/collar/equipment and pet sitting-order interpretation
also belong here. All stored fields remain optional, so older cached creatures still decode
but must be reread for the values. See README for format coverage and availability.

`EnchantmentDefinition.description` retains the definition's actual display component through
the shared `TextComponent.Content` interpreter (#327); Enchantment.DIRECT_CODEC reads that field
through ComponentSerialization.CODEC. It never guesses a language key from the enchantment ID.
Description work shares a 65,536-visit budget across the bounded registry
query, with 64 component levels and the existing file/count/byte limits. Missing, malformed,
dynamic or over-budget text leaves only the description unavailable; independent level, slot
and health facts remain readable. Content and its typed arguments are Codable snapshots, distinct
from Minecraft JSON interpretation. Old definition archives decode with nil descriptions.
Definition snapshots retain descriptions in their own identities. They are no longer archived in
RegionScanOptions, so description-only changes do not invalidate saved region facts. No region/chunk traversal,
component interpretation or interpretation-version counter changes here. This additive API
requires a minor release before fahlman/Chunksee#438 can adopt it; no release is claimed yet.
Non-finite description arguments retain stable, distinct definition identities through
InterpretationKey. Tests cover the real registry reader, changed argument kinds and resolving
the same RegionFacts archive with each definition snapshot.

`PlayerInfo.activeEffects`, `maximumHealth(enchantments:)` and `mainHandItem` expose saved player details.
`PlayerInfo.shortIdentifier(for:)` owns the eight-character lowercase UUID display fallback
shared by clients. It accepts a UUID without requiring a saved player record; full UUIDs remain
the identity for lookup and storage. The CLI's item and book searches use it, preserving their
output; other commands retain full UUIDs. This additive API is for
fahlman/Chunksee#438 (Claude-F450). No reader or cache interpretation changes.
PlayerInfo, LevelInfo and Chunk keep their full saved NBT internal; typed accessors own its keys.
ItemStack likewise keeps its components internal, preserving typed accessors, raw-input initializers
and the existing Codable representation.
`ItemStack.itemModelID` owns saved item-model reference selection. The explicit component uses
Identifier's codec; removal or malformed input stays unavailable. Without an override it uses the
item ID, matching the standard 26.3 Item.Properties prototype default. Registry/data-pack prototype
changes and trim/custom-model-data evaluation remain outside this API. GameAssets still owns
resource-path validation and model resolution, while app caches must key on the selected model.
No stored-field or cache-version change is needed for this computed reference.
`ItemStack.itemModelSelection` adds the saved trim-material identity and custom-model data through
the same model-reference owner. Its hashable ItemModelSelection is the client model-cache key, excluding independent tint values,
count, name and trim-pattern data. Current/removed trim suppresses legacy tag.Trim; an inline material
holder has no registry key and therefore selects the fallback. Malformed model/material values
remain unavailable. This reads the selection-driving identity, not the full trim codec or registry.
`GameAssets.itemModel(for:)` shares AssetItemReader and its bounds, with one case selector for GUI
and normalized trim keys. TrimMaterialProperty/ArmorTrim and the item componentization fixer
establish the behavior. Trim keys are interpreted independently of jar version labels; missing keys
keep the generic fallback, preserving untrimmed armor. Other live properties
keep their static choices, and defaultItemModel retains its existing behavior. These additive APIs
are for fahlman/Chunksee#390; client adoption and generated-palette images are separate. No serialized field, cache version, artwork or app presentation is added.
The #229 follow-up evaluates saved block-state properties, component presence/removal,
the next-damage break threshold and charged-projectile contents. SavedItemModelProperties owns
these immutable key projections; AssetItemReader uses its existing condition/case traversal.
Exact string bytes keep Java's Unicode identity, and unreadable unrelated properties remain
independent. Current fields/removals suppress legacy aliases. Component/block-property projections
are bounded to 4,096 entries and 64 KiB each; projectile inspection is bounded to 4,096 entries.
Item.components' code-only presence and omitted block-state/charge defaults come through the
single Tools/GameFacts generator, after binding DataComponentInitializers against the vanilla
registry lookup. Charge's rocket identity and enum strings are generated too. No hand-kept item
inventory, runtime Java dependency or new version gate is introduced. Relevant unknown prototype
facts remain unavailable; arbitrary prototype-component value equality for ignore_default is
not inferred from mere presence. The shared durability owner normalizes item identifiers.
Clients must include ItemModelSelection.savedPropertyStorageCost in their existing key budget
when adopting this additive minor-release API, tracked on fahlman/Chunksee#447. No retained-save
format or RegionFacts interpretation change is needed; ItemStack already preserves these fields.
The #183 extension exposes `ItemStack.customModelData`: typed floats, flags, strings and
RGB colors. Missing/removed data is known empty; malformed data stays unavailable. Current values
and removal suppress legacy CustomModelData; older numbers migrate to one Float. The four lists
share a 4,096-value bound and strings a 16 MiB bound. NBTNumber owns direct Java Float conversion,
including the NBT tag factories' zero normalization; the existing color reader owns RGB vectors
and declines nonfinite/out-of-range channels. Mixed-list wrappers are unwrapped by the NBT owner.
ItemModelSelection includes these facts, using game-compatible Float/Unicode cache identity.
AssetItemReader resolves readable custom conditions, exact string cases, scaled numeric ranges
and colors independently of jar version labels. Custom colors become existing constant tints, avoiding a new public tint enum case.
Case lookup is shared with GUI/trim; range lookup matches the game's stable Float sort and linear
versus binary search at 16 entries. Missing/out-of-range values use the game's per-property
defaults; unsupported selected branches stay unavailable. Default-only illustrations retain their
existing static policy. Selection runs outside the recursive visitor's stack frame, preserving the
64-node bound even in Debug. No app decoder, schema/cache change or live-state simulation is added;
client adoption follows release on fahlman/Chunksee#390. Actual official-class comparisons and
public-path tests cover numeric precision, missing/removal, malformed/bounded values, mixed and
array lists, Unicode cases, signed zero/NaN, duplicate thresholds, tint defaults and cached stacks.
The #189 prerequisite exposes `ItemStack.bannerDesign`, a typed optional base dye
and ordered layers with named or inline pattern holders. Current base_color/banner_patterns
components and explicit removals take per-field precedence over legacy BlockEntityTag values.
BannerPatternLayers, BannerPattern, DyeColor, BannerPatternFormatFix and the componentization
fix establish the 26.3 field shapes and 41 short-ID migrations. Missing values stay known empty;
unreadable fields, ambiguous simultaneous legacy list spellings, invalid numeric dye IDs and
over-budget input stay unavailable. Bounds are 4,096 layers and 16 MiB of pattern strings; no
render-layer limit or invented white base is applied. DyeColor owns the saved names and checked
legacy-ID ordering shared with the mob collar reader. Existing retained components
already contain these facts, so neither ItemStack Codable nor RegionFacts interpretation changes.
The model extension below owns supplied-jar resolution and picture selection. Sprite composition
and app cache adoption remain on fahlman/Chunksee#390. No artwork, image decoder, UI, mutable cache
or world write is added.

The #191 extension includes bannerDesign in the shared ItemModelSelection identity.
AssetPatternMaterial resolves named definitions from the supplied jar's banner_pattern data
resources and saved inline assets through existing identifier/path/JSON owners. The
special-model path emits one existing plate/handle geometry with a material carrying the
base skin and ordered dyed texture overlays. DyeColor owns the verified texture multipliers;
the renderer's missing-base white and first-16-pattern limit stay here, not in the saved reader.
Pattern JSON and overlays consume the common item budget. Plain/default shields and other
materials have no overlays; transforms retain the whole material. Missing/unsafe/malformed
selected definitions stay unavailable. Material adds Hashable for client texture identity,
without a mutable cache or new public enum case. No persisted facts or cache schema changes.
App adoption on fahlman/Chunksee#390 must composite these textures before projecting geometry
and account for retained design/overlay data in its existing caches. Resource-pack layering
and world registry overrides remain outside this supplied-jar API. Official BannerRenderer,
ShieldSpecialRenderer, Sheets and DyeColor establish the recipe; no artwork or UI is added.

The #197 banner extension uses that same pattern recipe and special-model geometry
owner. BannerSpecialRenderer's definition supplies the base dye and optional ground/wall
attachment; a saved base-color component does not choose the banner's dye. BannerRenderer's
dyed base and first sixteen patterns apply only to the cloth; support/pole faces retain the plain
banner_base skin. BannerModel/BannerFlagModel supply the cuboids and fixed phase-zero inventory
tilt. The existing transform owner preserves that angle under uniform perpendicular scaling and
rejects transforms that would shear it. The node's translation/scale and inherited GUI settings
remain separate. All materials share existing pattern/path/JSON budgets, without version gating.
No new public enum case, item catalog, image decoder, cache, app renderer or saved-fact change is
introduced. Official baked model and submitted-pattern comparisons accompany synthetic public
API tests; app pictures and published adoption remain separate on fahlman/Chunksee#390.

Its computed `dyedColor` and `customPotionColor` expose explicit saved RGB overrides, including
legacy tags and the older dye wrapper. Removed/malformed-present components suppress legacy
fallback. Dye vectors support finite 0...1 channels with the game's Float/floor conversion; other
vectors stay unavailable. The current codecs, legacy data fixers and item tint sources were checked
in the official 26.3 jar. Core NBTNumber owns Java numeric-to-int narrowing, shared by these color
readers and the existing effect-amplifier reader without changing the latter's behavior. No serialized
field or RegionFacts version changes: retained components already contain these facts. These APIs
are tracked on #145 for fahlman/Chunksee#390; normal potion-effect colors and app tinting remain
separate work. Missing explicit colors never become invented defaults.

`ItemStack.potionColor(gameDataVersion:defaultColor:)` owns the effect-based potion tint, using
that same explicit override reader and shared StatusEffect ID/amplifier interpretation. Visible
effects are weighted by level; zero duration does not remove a potion color. Removed/missing
contents or no visible effects uses the caller's definition default. Unknown needed registry
facts and unreadable color-driving fields remain unavailable. Sums are bounded to 4,096 saved
effects. Tools/GameFacts extracts the code-only MobEffect colors and visible Potion ingredients
from the game's built-in registries. Independent PotionContents.getColorOr outputs cover every
base potion, base/custom mixtures, every effect, weighted pairs and hidden particles. Generated
defaults apply across game version labels; the gameDataVersion argument remains for existing
callers. Unknown needed defaults still leave the color unavailable. This computed API changes
no serialized/cache interpretation or player-active-effect behavior. Image
tinting remains app-owned on fahlman/Chunksee#390.
Chunk's block-entity list and lookup expose BlockEntity identity/position values rather than NBT.
They retain list order/count and first local-column match, including unavailable fields, using the
shared saved-position reader. The values are projected only when requested; a lookup stops at
its first match, so region scans do not materialize an unused list. The CLI consumes the typed ID; low-level region/NBT reads and
specialized container/sign/spawner readers remain available.
The public NBT-taking initializers and low-level NBT/region/compression APIs remain public. These
breaking boundary changes are available in v0.37.0, with the README migration note
(fahlman/Chunksee#214). Saved-data interpretation and cache versions are unchanged.
`PlayerInfo.equippedItems` owns equipment-plus-selected-main-hand composition, preserving the
explicit saved main hand's precedence and excluding unselected inventory. Player health consumes
that same collection. This additive API is available in v0.32.0; app adoption remains on #51.
`PlayerInventorySection` owns hotbar/storage/ender-chest slot ranges. `PlayerInfo.inventorySlots(in:)`
returns ordered optional items, retaining empty positions and the original saved item slot numbers.
The existing inventory filter and selected-hand reader use that owner too. Layout ignores
missing/out-of-section slot numbers and keeps the last readable item at a repeated slot, matching
the app's existing layout and the game's loaded inventory. The selected hand now uses that same
hotbar, correcting its first-item choice for duplicate slots; explicit saved main-hand equipment
still wins. Raw inventories remain unchanged. This additive
API is available in v0.32.0; Chunksee's numeric section layout adoption remains on #51.
Shared health arithmetic lives in `EntityHealth`; player maximum health includes applicable saved
equipment modifiers and Health Boost. Item durability defaults are owned by `VanillaItemDurability`,
checked against 26.3, with explicit overrides and unbreakable/removed components respected.
`Creature.uuid` is optional for cache/source compatibility and preserves individual identity.
`NBT.uuid` owns UUID strings, four-int arrays and the enclosing modern/legacy entity compounds.
Embedded singleplayer records, pet identities/owners and attribute-modifier replacement use that
reader, so a legacy Most/Least pair and a current array identify the same player or modifier.

`Villager` owns the saved-field projection from one immutable `VillagerSavedData` input. It
computes profession, type and level once when reading or decoding that input, so views do not
reparse NBT. The single GameFacts tool extracts `Villager.createDefaultVillagerData` and binds
registered IDs to the inspected entity classes. A missing or unusable whole villager record
uses those defaults; a zombie villager's random profession remains unknowable. A compound
retains readable fields through codec partial results; level uses the shared NBT.javaInt owner
and the generated minimum/default. Missing or malformed identifiers use the codec default,
while readable custom IDs remain visible without claiming their registration. The extraction
registry's absence is not authority to replace an installed custom ID. There is no version
gate, mob membership catalog or biome/spawn inference.
`Villager.savedData` retains the original field and entity ID. A present wrapper with a nil
value means an absent saved field; no wrapper means unavailable provenance in an older archive
or caller-edited projection. Mutating profession/type/level retains the explicit projected
values and discards saved provenance, keeping one owner. Legacy standalone Codable records
retain known fields without invented defaults. New records encode only the saved input plus
the independent offers/trades. The computed `isUnemployed` uses the interpreted profession;
nitwits and custom professions remain distinct. It does not establish work/trade capability.
This #332 additive API and behavior correction requires a minor release and app adoption.
RegionFacts interpretation 34 rejects earlier cached creatures, and the release tool updates
the generated region-fact and asset digests. Public-path regressions cover both reader families,
partial numeric results, raw values, custom IDs, old/new archives, explicit edits and region scans.

`Villager.supportsTrading(using:)` combines saved offers with an immutable `TradingDefinitions`
snapshot from `World.tradingDefinitions(assets:)` or `GameAssets.tradingDefinitions()`. Saved
readable offers establish trading first. The single release tool extracts each profession's
actual `tradeSetsByLevel` links; trade-set folder names do not establish a new profession.
The selected runtime definitions, composed villager-trade tags and readable trade resources
establish potential candidates for the saved current level, clamped by the generated
VillagerData minimum. A known positive constant selection establishes true; a known empty
selection or a level with no code link establishes false. Missing code, level or resources and
dynamic selection amounts stay unknown. Offers are not rolled and merchant conditions, age,
sleep and sold-out status are not evaluated. Enabled folder/ZIP overrides use shared resource priority;
a malformed override never reveals the lower definition. There is no version gate.
This intentionally replaces the old no-argument property, requiring a minor release. The app must
retain the world's resource snapshot and pass it when adopting the release.
`Villager.offerState` owns initialized-offer state and recipe readability. AbstractVillager stores
every initialized offer list; MerchantOffers.CODEC omits Recipes when empty. Saved empty Offers
therefore returns false without consulting resources. TagValueInput.read keeps codec partial
values: non-compound Offers is uninitialized, while non-list Recipes is initialized empty. Only
uninitialized offers use current-level definitions. Incomplete lists retain their readable recipes and otherwise stay unknown, including
Offers-only records without VillagerData. The optional Codable state leaves older standalone
records' presence unknown without discarding trades. RegionFacts interpretation 20 invalidates
the former absence/empty/unreadable conflation. This additive API is the #228 follow-up to #267;
trade-price and sold-out numeric defaults remain a separate #222 code-fact finding.

`MapItem` owns banner positions: complete three-int arrays (verified in 26.3) and the existing
coordinate compounds. Omitted saved color/name remain optional; 26.3 omits white/unnamed defaults.
No map pixels or world files are changed when reading banners.
Banner names use the root saved-data version and Minecraft's generated absent-version fallback.
The extracted field-rename boundary determines when uppercase `Name` feeds the later text
conversion; after that boundary it remains readable remainder data. Lowercase `name` uses
the shared historical text conversion. Actual whole-root fixer outputs cover both spellings,
their collision, the field/text boundaries and the missing-version fallback.

`World.readMapItems()` returns a `MapItemRead` with readable maps, unresolved IDs and directory
listing completeness. `mapItems()` delegates to that one discovery owner and keeps its existing
readable-fallback behavior. Missing directories establish empty listings; other listing errors
leave absence unproven. A failed preferred file remains unresolved even if a lower-priority map
is readable, and a failed higher-priority listing leaves lower-priority values unresolved too.
Refresh clients can retain their prior values for those IDs and avoid removing absent IDs after
incomplete discovery. Only the game's canonical decimal filename is accepted in either layout;
leading zeros and a leading plus sign cannot substitute for the file the game reads. A bad
lower-priority copy does not invalidate a readable preferred map. This additive #324 API supports the app's approved
saved-map snapshot work in fahlman/Chunksee#469, requires a minor release before app adoption,
and changes no map decoding, pixels, region/chunk reads or cache interpretation.

`MapItem.rgb(forColor:)` owns saved-map byte interpretation. The single GameFacts release tool
extracts MapColor's base palette and Brightness multipliers, including transparent/unused
slots, and independently calls getColorFromPackedId for every possible saved byte. The public
decoder keeps integer channel scaling and applies generated facts without version gates.
Saved bytes, map loading, app rendering and RegionFacts interpretation remain unchanged.

`StatusEffect.savedID` and `BannerDesignReader` share generated historical effect/banner
identities from MobEffectIdFix and BannerPatternFormatFix. The release tool verifies every
mapping through full native-NBT PLAYER/BLOCK_ENTITY upgrades, including numeric edge cases
and unmapped names. Numeric effects use the existing NBT.javaInt conversion, making fractional
and wide numeric tags agree with the game. Unknown effect numbers stay unavailable; modern
and custom string IDs remain readable. Banner registry/texture resolution stays at runtime.
No public API or serialized RegionFacts meaning changes; interpretation remains 29.

`PlayerStatistics.unit(of:in:)` owns scaled-statistic units. Tools/GameFacts extracts the registered
Stats.CUSTOM formatter associations and checks every ID through public Stat.format outputs.
Generated units apply across saved version labels; historical names use the existing generated
statistic rename chain without changing saved counts or keys. Unknown or unscaled values remain raw. The existing
distances projection uses this owner instead of guessing from an arbitrary ID's suffix.
This additive API is available in v0.38.0; app names, locale, rounding and presentation stay in Chunksee,
with adoption on fahlman/Chunksee#298. No region-cache interpretation changes.

Creature owns mob interpretation through the saved Mob format: CanPickUpLoot,
PersistenceRequired and LeftHanded are all unconditionally written as booleans by Minecraft's
Mob serializer, including false. Health, Owner and the type's name alone are insufficient.
The same rule reads any type ID, including new/modded types, without a version catalog.
Tools/EntityTypes collects reproducible official class/save-code evidence for caller-selected
versions. Its ancestry output also supplies Tools/GameFacts's numeric appearance schemas; it
does not generate a mob-membership inventory. Membership still comes from the saved format.
Incomplete/edited records without the mob fields cannot establish membership; records given
those fields are interpreted as mob records. Raw entity reads preserve all records. Saved facts
are retained without a blanket recognition flag. Missing facts remain nil. Generated
health defaults apply to every version. Fixtures.mob supplies realistic synthetic
mob records for the shared test-support library.
The #316 flag-reader correction follows `Mob.readAdditionalSaveData` and
`ValueInput.getBooleanOr`: each membership field accepts any numeric tag through the shared
primitive-boolean reader. Readable false values still establish a field; missing or nonnumeric
fields do not acquire Minecraft's loading defaults. `NoAI` alone remains insufficient because
the serializer omits it when false. Public entity, passenger, player-carried and region/Index
paths share this boundary. RegionFacts revision 31 invalidates earlier omissions from readable
floating flags; terrain, light, assets and generated identities remain unchanged.
RegionFacts interpretation 16 discards earlier classifications, top-level-only entity scans and
omitted saved fields, including wild-mob appearance/equipment and unpublished 8–15. The separate
26.4 preparation needs a fresh version when integrating.

The #229 structural readers retain sign text and SpawnData regardless of the type's
name, and preserve known empty spawners whose nullable SpawnData is absent. Entity item queries
read InventoryCarrier's Inventory, ItemDisplay's item and LivingEntity's equipment in addition
to existing container fields. The shared equipment reader retains arbitrary saved slots and its
current-over-legacy precedence. Those source methods were checked in the official game jar;
no new type list is added. Dropped-item/player container exclusions remain unchanged. Numeric
legacy statistic keys retain their raw counts without invented IDs or units. Chunk decoding uses
the saved structure rather than the version label; named Level.Sections now uses the shared
legacy layout adapter, while numeric block storage remains unsupported. Chunk.dataVersion is
optional, so a missing version stays nil, and TerrainChunkFacts leaves the version out (#359). The
CLI prints `?` for a chunk without one. Saved item-model branches remain on #229.

The #235 reader retains variant strings, saved collar dyes and equipment without an
owner or type inventory. Numeric appearances use the generated schemas in GeneratedMobAppearance;
an unknown value leaves only that fact unavailable. Current/legacy equipment parsing has one
owner in EntityEquipment. Existing collar defaults and sitting-order policy stay intact. Saved ChestedHorse creates a
descriptive storage item only when a readable saved storage slot is absent. Its flag uses the
shared primitive-boolean reader, following AbstractChestedHorse.readAdditionalSaveData's
ValueInput.getBooleanOr(false): numeric tags narrow to a byte, floating tags use the game's
floor conversion, and missing or nonnumeric flags add no chest. Explicit saved storage still
wins and unfamiliar type IDs stay readable. The #316 correction advances RegionFacts to 32
for changed descriptive equipment; terrain, light, asset and generated identities stay intact.

The #278 additive `CreatureAppearance.colorSource(for:)` supplies a renderer RGB multiplier or
adult texture ID for a known saved variant. The single release tool extracts the sheep wool
multiplier and axolotl texture choices from their actual renderer code, with method-output proofs;
there is no hand-kept presentation palette or version gate. Unknown species/variants retain their
appearance but have no color source. Texture bytes remain in the installed game; image decoding,
representative sampling, contrast, names and live UI state belong to the app. This is a saved-color
source, not full entity rendering or a live jeb_ animation. No saved-data or RegionFacts change.

The #228 equipment row removes legacy saddle/decor/armor species inventories and
the pet-only empty-equipment default. Saved fields identify these formats on any type, including
custom IDs. LivingEntity omits empty equipment and defaults missing equipment to new EntityEquipment;
the reader reports an empty dictionary for that omission, independently of ownership or version.
Unreadable saved fields remain unavailable without discarding other readable fields. Current
equipment compounds, including empty ones, supersede legacy fields. HorseBodyArmorItemFix supplies
ArmorItem's old-chest clearing behavior; DecorItem retains that slot. SaddleEquipmentSlotFix supplies
the older Saddle flag's item; a saved saddle/SaddleItem takes precedence. Both this item and
AbstractChestedHorse's attached-chest item identity are regenerated by the one release tool.
Health and entity-container queries use the same decoder; storage remains descriptive, separate
from carried items. RegionFacts interpretation 19 invalidates previous equipment/cache results.
No public signature or serialized shape changes; older standalone Creature records still decode.
RegionFacts interpretation 37 adds three saved facts to Creature (fahlman/Chunksee#16), read from
any mob that has them: `sound_variant`, a baby state from `Age` or `IsBaby`, and NeutralMob's anger.
`Age` counts only beside `ForcedAge`, which AgeableMob saves with it; a tadpole's own `Age` runs from 0
until it becomes a frog.
CreatureAnger owns the game's isAngry rule and takes the world's game time, so an expired grudge
never reads as angry. `AngerTime`, which older games saved as remaining ticks, keeps that meaning.

The remaining #235 formats add rabbit codes, tropical-fish packed pattern/size/colors, fox and
mooshroom Type strings, saved panda genes and the shared Villager.type projection. String values
are retained as-is. Numeric codes, body shapes and gene recessiveness are generated from the
official game. A panda's look follows Gene.getVariantFromGenes; independently readable genes,
colors and horse markings survive an unknown variant. CreatureAppearance.variant is now optional,
an intentional breaking API requiring a minor release; traits is an optional dictionary of
engine keys, leaving labels/order to clients. RegionFacts interpretation 18 invalidates prior
cached omissions and health assumptions. No new version gate or value inventory is added. Kit/Index/CLI uses were audited;
the app's PetDetailText.appearance must unwrap variant and render other known facts when it
adopts the release, tracked on fahlman/Chunksee#432/#438. The held app checkout is not changed here.
