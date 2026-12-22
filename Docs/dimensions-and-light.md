# Dimensions, biomes, light and time

Dimension settings, data packs, biome definitions, sky light, clocks and natural spawns. Part of the project's
[repository instructions](../REPO_AGENTS.md): what is written here is still a rule.

`DimensionType` owns validated build bounds, logical height and the ceiling flag.
The no-argument dimension queries are removed: callers must explicitly supply selected assets
or `nil`. This source-breaking change requires a minor release and app adoption on fahlman/Chunksee#431.

`World.dimensionTypes(assets:)` follows saved dimension-to-type links in modern world-generation data
or legacy inline settings. Enabled folder packs resolve in reverse priority order; game
definitions come from the supplied jar. Missing, malformed or unresolved values remain absent.
Experimental packs, overlays and filters are not resolved, so an unsupported higher-priority
pack blocks lower fallbacks. This narrow reader does not infer types from dimension IDs, infer roof
Y from logical height, load a complete game registry, or cache metadata. Path checks keep reads
within the selected pack; file-read failures propagate. The fields, bounds and pack priority were
checked against the official 26.3 DimensionType/LevelStem codecs and resource manager; the saved
mapping was checked in the committed ChunkseeTestWorld 26.3 metadata. This additive API is
introduced for v0.33.0, with app adoption on fahlman/Chunksee#248 and shared ownership on #51.

The unreleased #175 extension adds optional `DimensionType.time` (DimensionTime), with the
fixed-time/skylight flags, optional default clock and unresolved timeline tag/list.
Identifier owns normalization. Missing optional fields use only the codec's verified defaults;
malformed time metadata remains unavailable without discarding independent build limits.
The dimensionTypes/dimensionSettings overloads accepting GameAssets use the caller-selected
jar through the shared World.resourcePacks owner and WorldResourcePack registry, independently
of version labels. A missing or malformed definition remains unavailable; copied dimension and
noise defaults have been removed. Inline facts remain readable without game resources, including
when the source list exceeds the shared 64-pack bound. Cancellation also stops inline-only queries.
This metadata query adds no tag expansion, registry
validation, timeline evaluation, cache or presentation owner. App lighting remains on fahlman/Chunksee#357.

`RegistryReferences` owns the tag-or-ordered-list shape shared by dimension timelines and trade
sets, including the JSON, NBT and public Decodable paths. `DimensionTime.Timelines` remains a
source-compatible alias with the same cases and conformances; the shared public type is additive.
Identifier owns syntax normalization. Metadata retains unresolved IDs even when they are not
usable file paths. Trading retains GameAssets.resourceID's path validation, whole-list budget
charge and ordered per-member resource reads, including reads before a later malformed member.
The shared parser accepts consumer readers so consolidation does not eagerly validate a list and
change later answers near the query budget. Tag expansion, null/default policy and trade amount
evaluation stay with their existing owners. No generated data or interpretation identity changes.

Internal `LightingTimeline` and public `SkyLighting` own the five sun/moon/sky-light timeline attributes for
fahlman/Chunksee#357. GameAssets reads definitions independently of version labels; the same immutable sampler
handles scalar, RGB and discrete tracks, preserving clock identity, periodic wrap and ordered
duplicate-tick jumps. Linear/constant/cubic-Bezier easing and the documented simple modifiers
are supported; other relevant forms stay unavailable. Float colors retain full precision.
Timeline/AttributeTrack/KeyframeTrackSampler, EasingType, AttributeTypes and ARGB establish the
codec and sampling behavior. The read is bounded and only projects those five attributes, not
unrelated tracks or time markers. Base attributes come explicitly from the caller; results are
intermediate, with no final range clamping, weather or spatial effects. This additive API is
unreleased on #177. The extensions below supply world pack/tag resolution and static dimension
attributes; app drawing remains separate. No chunks, serialized facts, cache
version or image decoder changes.

The unreleased #179 extension adds independently optional `DimensionType.baseSkyLighting` for
readable definitions. It applies supported dimension environment-attribute entries to the registered
sun/moon/sky-light defaults before timeline layers. JSON and NBT adapt only supported primitive
forms into the shared LightingValue codecs and modifier arithmetic. NBT owns the exact single
empty-key mixed-list wrapper interpretation, without changing raw NBT or serialization. Both static and timeline
attributes use one normalized identity/alias/entry-bound owner. The existing type decoder reads
JSON once. EnvironmentAttributeMap, its Entry codec, EnvironmentAttributes and the four installed
dimension definitions establish defaults, shorthand/expanded entries and per-attribute override
bounds. Unsupported relevant entries make the base unavailable while build/time facts remain
independently readable. Folder/ZIP/jar priority is shared with the other resource queries;
version labels do not gate these facts. Unrelated attributes, complete registry validation, final
clamping, weather/spatial layers, cache ownership and app rendering remain outside this reader.

The #316 environment-attribute correction retains native NBT until LightingInput selects the
field's codec. FLOAT consumes NBT.javaFloat directly; packed RGB consumes NBT.javaInt before
extracting channels. Three-channel lists and native arrays retain FLOAT conversion, including
the existing single empty-key mixed-list wrapper. Hex strings share the JSON color parser.
LightingValue still owns modifier dispatch, arithmetic and per-attribute override ranges;
ordinary modifiers use their own argument codec. Final SkyLighting and monster-light values
retain their existing finite-value requirements. A nonfinite packed numeric input can become
a valid finite color, so that restriction never precedes the INT conversion.
The actual EnvironmentAttributeMap.CODEC proof covers 190 preserved binary fixtures and 15
labelled factory inputs, in direct/override/add forms for angle, ranged factor and RGB fields.
Captured outputs supply the regression expectations; public dimension reads verify intact
build/time metadata, JSON agreement and unchanged saved files. AssetJSON no longer accepts
NSNumber numeric fallbacks; parsed JSON keeps the single original-token owner.
Lighting's JSON FLOAT adapter also preserves overflow to infinity until its modifier and final
value checks. Scalar minimum and clamped RGB subtraction can produce finite results from those
arguments in both formats. Other AssetJSON number/channel callers retain their finite-only
contract. TimelineTrack retains its existing finite-keyframe policy at frame construction.
The shared Float extrema also preserve Java Math.min/max NaN propagation and signed-zero order,
verified through the actual environment field codecs alongside the overflow modifier cases.
This slice changes no public API, region/chunk traversal, saved-light decoding, rendering or
serialized RegionFacts. The affected dimension facts are recomputed, and resolved monster-light
rules remain whole-value cache inputs. Generated facts and all interpretation identities stay
unchanged. It requires the ordinary package checks; no renderer/region-read timing is claimed
or required for this slice. Other saved numeric fields remain on #316.

The unreleased #181 extension adds `World.savedSkyLighting(assets:)`: base and timeline layers at
named saved ticks, through existing dimension/clock readers. WorldResourcePack owns both
first-present definitions and low-to-high resource stacks, including listing/containment and
absent-versus-unreadable semantics. ResourceTagReader owns bounded tag composition, ordered
membership, replace, optional references and query-local memoization for every registry.
WorldTimelineReader supplies typed timeline validation through that owner. Direct lists preserve
duplicates. TagLoader, TagFile, TagEntry, DependencySorter and the shared official sampler establish
behavior. Malformed/cyclic selections conservatively remain unavailable rather than reproduce
partial-registry recovery or depend on hash ordering. Empty lighting tracks impose no clock;
fixed-time/default-clock metadata never overrides a timeline's own clock. There is no elapsed-time
simulation, final clamping, weather/spatial layer, app state, persistent cache or serialized-fact
change. Publication and native drawing adoption remain on fahlman/Chunksee#357.

The unreleased spawn-light extension for fahlman/Chunksee#86 adds independently optional
`monsterSpawnBlockLightLimit` and `monsterSpawnLightLevel` facts to that type. Constant scalar,
constant-object and uniform IntProvider thresholds expose only their inclusive 0...15 bounds;
unsupported distributions stay unknown, without sampling or inferring a spawn probability.
Missing/malformed light fields do not discard valid build bounds and do not fall back to vanilla.
Vanilla values come from the selected game jar whatever its version; inline and enabled folder/ZIP
overrides share the existing resource path. DimensionType.MonsterSettings, IntProviders, ConstantInt,
UniformInt and the four official dimension definitions establish their fields and bounds.
`Chunk.isLightOn` exposes the saved validity flag, defaulting false when absent/skipped.
Chunk-level blockLight/skyLight accessors require that flag and a complete section nibble array;
missing arrays remain nil, even in a valid chunk. Raw ChunkSection access remains unchanged.
SerializableChunkData and DataLayer establish the flag/array meanings. Terrain skipping is
unchanged, so requesting this metadata adds no work to the ordinary map scan. This is not a
spawnability solver: surfaces, space, biome membership, time/weather and mob-specific rules
remain outside these facts. App adoption, optional light reads and rendering/timing follow separately.

The #185 prerequisite adds `World.nightMonsterLighting(assets:)` and `MonsterSpawnLight` for
the ordinary monster light check under a clear-night scenario. `DimensionType.baseSkyLightLevel`
is an independent gameplay projection; malformed visual and gameplay attributes do not discard
each other. EnvironmentAttributeMap owns their shared JSON/NBT entry codecs, normalization,
alias rejection and bounds. TimelineInput owns the common header and periodic sampling, while
the existing WorldTimelineReader is generic over the projection so tag/pack semantics remain
single-owned. Its query guard and world/assets initializer also own the enabled-pack bound
and caller-selected game resources; both projections keep lazy resource reads. Existing visual
lighting still ignores gameplay tracks and time markers.

MonsterLightTimeline evaluates selected gameplay tracks at the first declared midnight on one
clock and period; missing/conflicting markers, unsupported tracks or another relevant clock/period stay unknown.
Static levels need no marker and no-skylight dimensions need no sky data. This deliberately does
not infer future alignment across clocks or apply saved time/weather. Final gameplay clamping,
integer sky darkening, both monster light gates and horizontal brightness bounds stay in Kit.
A valid block-light value can rule out a pass without a sky value; stale chunk light remains
unknown regardless of either channel.
The result means some random draws can pass the ordinary light check, not spawn probability or
full spawnability. Chunk's opt-in terrain-plus-light profile retains only the light channels and
validity flag beyond ordinary terrain; stale/malformed arrays never become zero. No app parser,
propagation, persistent cache, serialized fact or ordinary terrain-cost change is introduced.
Official 26.3 Monster, Level/LevelReader, LevelLightEngine, environment attribute and timeline
codecs establish these rules. App drawing and layer-on/off measurements remain on app#86.

The #187 extension adds Chunk.resolvedBlockLight, consumed by MonsterSpawnLight. Omissions in
valid saved lighting use the generated BlockLightSectionStorage absent-layer value regardless
of save version. SerializableChunkData omits null/empty layers. The release tool constructs empty
storage and calls the actual read at varied coordinates without a world or propagation.
ChunkSection retains tag
presence so a malformed present value cannot become zero. Raw light accessors remain unchanged;
missing sky data stays unknown. Callers must retain all light fields
(or use keysNotNeededForTerrainAndLight); selectively skipping only BlockLight loses provenance.
Ordinary terrain reads skip isLightOn as before, so they remain unavailable to this query.
The public query checks local X/Z and Int32 Y. It adds no asynchronous work or cancellation owner,
persistent fields, RegionFacts cache version, light propagation, or app-side rule. App adoption
must invalidate cached light-overlay pixels when updating to the changed interpretation.

Enabled ZIP packs now use the same priority as folders. `ZipResources` validates their complete
central directory and matching local headers before a missing resource can permit fallback.
It reads ordinary stored/deflated entries with exact UTF-8 names, using the existing public
zlib API through `Compression` for bounded raw deflate and checking CRC and exact output size.
Duplicate names, overlapping records, encrypted, ZIP64, multipart, unsupported compression and
malformed archives stay unavailable. Requested JSON payloads have a 16 MiB bound; an invalid
present override still blocks fallback. No file is extracted, no private SDK declarations or
new dependency is added. Layout follows PKWARE APPNOTE 6.3.10, sections 4.3–4.4. This support
is available in v0.40.0, with separate app adoption on #51.

`WorldResourcePack` owns enabled data-pack priority and safe paths for both dimension settings
and biome definitions. Vanilla resources use the caller's game archive through the same ZIP path, so a
malformed vanilla entry also shadows a lower-priority pack.
`World.resourcePacks` is the shared game-archive and saved enabled-pack owner for dimension,
biome, timeline, tag and enchantment queries. It accepts any supplied game jar, including one older than the save or
one used with an unlabeled save, matching Minecraft's use of its running game's resources.
The caller chooses the game; missing/unreadable resources remain unavailable. This implements
Ryan's settled WWMD correction on #217. Its 64-pack bound also supplies lighting's preflight; over-budget biome
queries return no definitions. The dimension readers use the same owner and preserve independently
readable inline facts without substituting copied game data for missing resources.
`GameTag`, `GameAssets.tag(_:in:)` and `World.tags(for:in:assets:)` read tag declarations for any
registry from the supplied jar and enabled folder/ZIP packs. Registries.tagsDirPath uses the
registry ID's path; member and tag namespaces are preserved. Five registries (block, entity_type,
fluid, game_event, item) had plural folder names in older games, as 1.18.2's TagManager maps them.
GameFolderNames owns that choice (#371): the selected jar's own tag files show which names it
uses, and that one spelling covers every pack and nested reference. Only files that the registry
listing accepts count, by path. The names are read once, when the jar is opened, so they stay the
same if its file changes later; its contents are then unavailable as before. The spellings are never
combined and no version number is read. Without a jar the current names stay, because pack files
can't show which game loads them. TagLoader/TagFile/TagEntry establish
pack order, replace, optional references and first-occurrence ordering. A replacing high layer
does not need lower sources; a missing or unreadable required input otherwise leaves the tag
unavailable. Malformed/cyclic selections remain conservative rather than reproducing partial
registry recovery. Valid empty tags remain distinct from unavailable tags.
The public value describes declared IDs and retains each member's required flag; it does not
guess whether an optional member exists in a live code-defined registry. Typed timeline reads
add their existing definition validation. All consumers share ResourceTagReader and its query
budget; no mutable cache escapes the read. No version inventory or new dependency is added.
The world query uses the selected jar and saved enabled-pack list, independently of version labels.
These additive APIs implement #233; structure/ore/POI/item consumers are separate changes.
World.possibleBiomes(in:assets:) implements #223 by reading the three standard dimension
association tags through this owner. The standard dimension-to-tag association is format
vocabulary; all biome membership comes from the supplied files and enabled packs at runtime.
Missing/unreadable tags and custom dimensions without a standard association return nil;
known empty tags remain empty. This is not proof of saved usage or custom-generator output.
Dimension.vanillaBiomes and its hand-copied inventories are removed, an intentional breaking
API change requiring a minor release and app adoption. No per-snapshot biome list is maintained.

`BiomeDefinition` and public `World.biomeDefinitions(assets:)` expose
base temperature/downfall, RGB water and optional grass/foliage/dry-foliage colors,
and the saved grass modifier from any version whose resources parse. World queries discover
registered IDs and use the saved enabled-pack list. Internal single-jar/requested-ID conveniences
share the reader for focused tests. Save/jar version labels do not suppress
readable definitions, including for older or unlabeled saves. A missing jar makes vanilla
unavailable without discarding higher-priority pack overrides. No biome-color table, scan,
cache or game-registry validator is added. The shared AssetJSON/RGBColor reader handles the
hex/integer/channel forms. Unknown grass modifiers retain their raw strings and leave only
resolved grass color unavailable; other colors and climate remain readable. The added
GrassColorModifier.unknown case requires a minor release for exhaustive-switch compatibility.
Malformed fields remain unavailable. Shared AssetJSON conversion follows Gson's integer
truncation/narrowing and direct Float parsing before these fields' own validation.
Official 26.3 Biome.ClimateSettings, BiomeSpecialEffects and ExtraCodecs codecs establish these
fields; an independent codec comparison matched all seven exposed fields in all 67 vanilla
biomes. Synthetic tests cover priority, invalid-present shadowing, unsupported packs, missing
version labels/jars, paths and unchanged inputs. The unreleased #217 correction removes both
world and direct-jar version gates; parsing, priority and bounds retain one owner. It changes
no public signature or serialized facts. These definition APIs are available in v0.52.0 for
fahlman/Chunksee#361.

The new `World.biomeDefinitions(assets:)` overload discovers the complete biome-definition
catalog without reading chunks. `WorldResourcePack` lists candidate IDs from its enabled folder
or ZIP sources, then the same requested-ID reader applies priority and invalid
override shadowing. ZIP names come from the existing validated directory without reading entry
payloads. Folder discovery preserves containment and matches 26.3 `PathPackResources.listPath`:
`Files.find` receives no `FOLLOW_LINKS`, so linked category folders, descendant directories and
files are not registered. Contained namespace aliases are allowed. Only listed entries participate
in catalog priority, so a higher link cannot override a lower real entry. The shared resource
reader still owns payload/invalid-present handling. A prepared `WorldResourcePack.Registry` now
applies the same listing eligibility to requested biome IDs and dimension-type/noise-settings
references, correcting their earlier direct-resource lookup. This matches saved-world
`ResourceManagerRegistryLoadTask`; the direct `getResource` path belongs to network registry
loading. Each needed category is prepared once per query; inline definitions do not list resources,
and type-only queries do not open generator files. Unknown or changed archives cannot expose lower
definitions. Nested IDs remain canonical; unrelated resources and invalid names are excluded.
The app can retain the resolved snapshot and derive tile identity from its values, rereading it
when resources change. No chunk scan, mutable cache, image decoder or second pack reader is added.
The all-biome API is available in v0.56.0 for fahlman/Chunksee#361. The subset/dimension eligibility
correction is unreleased, tracked on #163. Public-path regressions cover category/descendant/file
links, namespace aliases, lower real-resource fallback, malformed overrides and unreadable regular
files. Directories named with a .json suffix are not registered files.

The companion `World.dimensionSettings(assets:)` reads that same mapping once for independently
available dimension types and noise-generation facts. `NoiseGenerationSettings` reads inline
or referenced `minecraft:noise` settings; vanilla bounds and sea levels come from the supplied game resources.
Its optional `seaLevel` reads the root `sea_level` signed 32-bit integer independently of the bounds.
Absent or malformed sea levels stay nil without discarding readable bounds or taking another
pack's value. Values outside the generation/build range remain unchanged, matching the game's
Codec.INT's lack of a range constraint and the floating-islands preset. Numeric decoding follows
the existing bounds reader: integral NBT tags and integer-valued JSON numbers (including `63.0`)
within Int32 are accepted; floating-point NBT tags, fractional JSON values and overflow stay nil.
This is deliberately stricter than the game's `Number.intValue` conversion, which can truncate or
narrow such numbers. The app owns how to use these facts in a height scale; no actual water surface
is inferred. This additive field supports fahlman/Chunksee#388 and #356, with publication and app
adoption handled separately.
The existing type-only API shares the resolver but never opens generator resources. Empty noise
heights remain valid; unknown generator kinds and unresolved settings remain unavailable.
DimensionType owns the common packed-Y validation, with its extra nonempty-height requirement.
`surfaceRuleRange(in:)` follows WorldGenerationContext/VerticalAnchor's max-of-minima and
min-of-heights calculation, not range intersection or logical height. It describes surface-rule
anchors, not a verified physical roof. Official 26.3 bytecode/JSON and the frozen world copy's
saved generator references were checked without writing to the copy. These additive APIs are
available in v0.40.0; app ceiling-context adoption remains on #51. Cave inference
and app colors/view policy are unchanged.

`World.clockTimes()` owns named saved-clock whole ticks, normalizing IDs through Identifier
and using the existing savedData/NBT readers. `dayTime()` consumes that owner. Legacy DayTime
fills only a missing valid Overworld record; ambiguous aliases are omitted after that fallback,
while other malformed records do not discard unrelated clocks. File errors propagate. The 26.3
ClockState/PackedClockStates codecs establish the saved field and named-map shape. This API does
not simulate time, evaluate timelines, validate registry membership or infer a dimension's clock.
The additive reader is unreleased for #173 and fahlman/Chunksee#357; no serialized cache changes.

TimelineTiming adds a clock/period projection through the existing TimelineInput decoder for
#228 and #232's day-length rows. GameAssets and World read any parseable timeline header; World
uses enabled folder/ZIP pack priority through WorldTimelineReader, now sharing resourcePacks
instead of owning a separate jar-version gate. The official Timeline codec supplies required clock and optional
positive-Int32 period_ticks; track contents and time markers are not interpreted by this query.
position(at:) uses Timeline.getPeriodCount/getCurrentTicks signed division and remainder without
simulating time or narrowing the saved integer to a command result. Negative remainders and
signed extremes remain readable. Nonperiodic timelines have no cycle. CLI summary reads the
day timeline's own named saved clock; `summary [game.jar]` supplies optional game resources,
and absent timing retains raw ticks instead of assuming a day length. Zero-based day numbering
matches Minecraft's DebugEntryDayCount/F3 counter. Public additive APIs require a minor
release; app adoption remains #232 item 5. No serialized facts or RegionFacts version changes.

`MobSpawnSettings` owns static dimension-plus-biome natural-spawn candidates. DimensionType exposes
its independent `baseMobSpawnSettings`; World.biomeSpawnSettings(for:base:assets:) and the standalone
GameAssets query apply runtime biome attributes to that explicit base. Direct overrides and overlay
category replacement follow EnvironmentAttributes.NATURAL_MOB_SPAWNS and MobSpawnSettingsModifier;
an empty named category replaces rather than inherits. Unknown bases do not hide readable overlay
categories. Type IDs and weights remain independently available, and positive evidence survives an
unrelated unreadable entry. Native NBT weights use the shared Java integer conversion before the
nonnegative-weight check, matching NbtOps/Codec.INT and MobSpawnSettings.CODEC for fractional,
narrowed, bounded and nonfinite numbers. Unreadable weights do not hide saved type IDs.
Shared pack priority, containment, cancellation and ResourceReadBudget
apply; colors/climate do not control these facts. BiomeResources is the single jar/World lookup
owner for both color and spawn projections, with shared ID normalization, 4,096-biome and resource
byte limits, including all-biome color discovery. GameAssets.resource owns both assets/data paths.
GeneratedMobSpawnFacts supplies only the code's
attribute default and omitted-weight rule through the one release tool. No biome list, dimension-name
gate or actual-spawn probability is inferred. Counts, costs, light, height, structures and dynamic
environment layers remain separate. These additive APIs are unreleased for #232 item 4; no chunk
reader, serialized/cache data or slime-chunk arithmetic changes. App adoption follows release.
