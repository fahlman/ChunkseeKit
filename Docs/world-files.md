# World files

Regions, chunks, positions, scans, NBT and world-level saved data. Part of the project's
[repository instructions](../REPO_AGENTS.md): what is written here is still a rule.

`BiomeSampler` owns 26.3's seed-derived nearest biome-cell selection for four-block palettes.
It hashes the raw world seed once with Apple's CryptoKit SHA-256 and uses the game's wrapped
integer mixing, signed coordinate conversion and corner tie order. `cellOrigin(at:)` returns
the chosen cell's block origin, which can lie in a neighboring chunk/section. Out-of-Int32 input
is unavailable; the output is not narrowed, so extreme valid source coordinates cannot alias
another cell. `cellOrigin(at:in:)` applies the verified 26.3 source-chunk Y clamp using the
existing validated DimensionType's build limits, independently of logical height. It does not
read files, fill missing data, blend colors or change per-block palette semantics. Ordinary Chunk.biome remains a direct saved-cell
lookup. The API is for fahlman/Chunksee#361; app neighbor-data integration is separate. No
serialized facts or RegionFacts interpretation change.

`Chunk.biomeSnapshot` projects an immutable ChunkBiomeSnapshot retaining only section Y values
and biome palettes. It does not keep the raw chunk, blocks or light arrays. Full Chunk/ChunkSection
and this view share one section lookup and cell/per-block addressing rule, preserving missing,
sparse, duplicate-height and invalid palette-reference behavior. Layout availability follows
the shared decoder, including one-name palettes' layout from the chunk's format. It performs
no I/O, nearest-cell selection, height clamping or color blending. This API is for
fahlman/Chunksee#361 so the app can reuse decoded neighbor biomes without retaining whole
chunks or decoding them twice. No stored facts or RegionFacts interpretation change.

One-name biome palettes (#217): Minecraft omits packed data from a section with one biome in
both the four-block-cell and per-block layouts. Its MoveNoiseBiomesFix (data version 5116 in
the final 26.4 client) renames the root `Status` to `status` in the same upgrade that moves the
old cells to `noise_biomes`. The chunk therefore passes its spelling to section reading: such a
palette is per-block under `status` and cells under `Status`. With neither key it keeps cells;
with both, the lowercase key wins, as for `Chunk.status`. Packed data still decides alone, and
biome names are unchanged. Terrain revision 3 records the changed `hasPerBlockBiomes` answer;
region facts, block counts and light inherit the new terrain identity without their own
revision. Every skip profile keeps the root status.

Finished chunks awaiting per-block biomes: MoveNoiseBiomesFix only moves the old cells to
`noise_biomes`. It sets `status` back to `minecraft:noise_biomes`, records the status the chunk
had already reached as `retrogen.target_status`, and leaves the per-block biomes to the `biomes`
generation step when the game next loads the chunk. A world upgraded without visiting every area
keeps most of its chunks in this state. `SavedGeneration` owns what the root keys mean, for all
readers. A chunk is finished when either status is `full`, as in the game's
`ChunkAccess.getHighestGeneratedStatus`, which takes the later of the two. While `status` is before
`biomes` (`empty`, `structure_starts`, `structure_references` or `noise_biomes`, the fix's
STATUSES_WITHOUT_BIOMES in the generated facts), a section's biomes are its `noise_biomes`, always
4×4×4 cells; a `biomes` saved beside them holds only the default biome, so it is never read then. From the
`biomes` step on, `biomes` is read and leftover `noise_biomes` are ignored. `Chunk.status` stays
the saved value. Terrain revision 5 records both answers; region facts, block counts and light
inherit it. Upgraded chunks can have no heightmaps, which the column surface reader already handles.

Finished Overworld chunks from before 1.18: ChunkHeightAndBiomeFix (data version 2832) sets the
status of a chunk with bedrock in its lowest layer back to `empty`, so that the game adds the part
below Y 0 when it next loads the chunk. It records the old status in
`below_zero_retrogen.target_status`, but writes `heightmaps` for `full`; RemapChunkStatusFix (3450)
renames that to `minecraft:spawn`. MoveNoiseBiomesFix renames the record to `retrogen` and marks it
`has_below_zero_retrogen`. Optimize World saves every such chunk in this form. `SavedGeneration`
counts these targets as finished only in a record for the part below Y 0. A chunk that had really
stopped at that step looks the same; its terrain and features were complete too. The game's own upgrade
supplies both status lists (`GeneratedLegacyChunkFacts`) and a finished and an unfinished chunk in
all three forms (`GeneratedLegacyChunkProofs.unloaded`). Terrain revision 5 covers this too.

Minecraft 26.4 reading rules (#217): `NamespacedSchema.ensureNamespaced` became textual, so
SaveDataUpgrade's one `ensureNamespaced` adds `minecraft:` to any string without a colon (and
`minecraft` before a leading colon), whether or not the result is a valid identifier. Renames,
attribute prefixes and item flattening all look names up through it. Gson 2.15 no longer rejects
an integer whose wrapped long accumulator reaches zero, so AssetJSON reads integers past the long
range as numbers, within StrictJsonParser's 1,024-character token limit. Terrain revision 4 and
assets revision 3 record these handwritten changes; light, region facts and block counts inherit
terrain revision 4.

The #128 `Chunk.keysNotNeededForBiomes` profile extends the terrain skip set with
`block_states` and `Heightmaps`. Neighbor-only readers pass it to RegionFile, construct the
existing Chunk and retain its biomeSnapshot; no second decoder or cache is introduced.
Cell/per-block lookup and missing-data rules stay shared. As an explicit partial read, it does
not validate skipped block palettes, while malformed biomes and required identity fields still
fail. Existing terrain/light profiles and stored facts are unchanged. A bounded real-renderer
comparison is a prerequisite to a performance claim.

The library's public `BlockPosition` owns conversion from exact positions to whole containing
blocks. Its `coordinate(containing:)` function handles one axis; its failable XYZ initializer,
entity-container reads and CLI creature/player output share that rule. Negative fractions round
down, and nonfinite/out-of-range coordinates are unavailable. The CLI retains those records with
unknown positions; the container reader omits an unmappable container while keeping its neighbors.
`BlockPosition`, `ChunkPosition` and `RegionPosition` own block/chunk/region conversion,
including negative containing coordinates and checked multiplication for region/chunk origins.
Their typed Dimension overloads and the older integer overloads share those rules. PlayerInfo's
exact Location exposes a checked containing block without changing its saved decimals.
X/Z-only callers use `ChunkPosition(containingBlockX:blockZ:)` and `localColumnIndex(blockX:blockZ:)`;
the full BlockPosition conversion delegates to the same initializer. RegionPosition owns its
public block-side constant, independent of renderer pixels. Available since v0.31.0; see
fahlman/Chunksee#214 (Claude-F2 on #232). `Identifier` owns the default namespace and 26.3
character validation. Dimension/effect/enchantment readers use it; malformed saved
identifiers become unavailable. The empty-path codec value is retained, but
World.dimension still requires a nonempty path and rejects an explicit empty namespace.
Identifier syntax is not file-path validation. PlayerInfo and MapItem share the unknown-dimension description
next to the NBT dimension-tag reader: raw strings and integers remain readable, unsupported tag
shapes use `?`, and missing values remain absent. This replaces the player's debug-NBT fallback;
it changes no public signature or RegionFacts value. POI, map banners and paired block locations share the int-array
reader; only map banners retain their existing legacy coordinate-compound fallback. Chunk,
containers, signs and spawners share modern block-entity list/position readers. This adds no
legacy terrain support. These public APIs are available starting in v0.30.0.
The #360 cleanup removes `SaveVersion`, its `DataVersion` alias and
`Dimension.dataDirectory`, which have no production callers inside Kit. Kit's two fixture
callers retain their numeric values in test support/tests. A client's fixture can do the same. Its
production code must drop the version comparison and read the saved structure, or use Kit's readers.
Neither may introduce another release catalog. No
Kit reader behavior, saved field or cache interpretation changes. The four test-only
conveniences `GameAssets.biomeDefinition`, `World.biomeDefinitions(for:assets:)`,
`GameAssets.lightingTimeline` and `Chunk.surfaceHeights(height:)` are internal in this cleanup,
along with the jar-only helper's `LightingTimeline` result type. Their existing behavior tests
use `@testable import ChunkseeKit`. Production clients use the
public complete-biome snapshot, saved-world lighting and column traversal APIs.
The CLI structure scan streams each region through `RegionFile.forEachChunk`, then uses
`Chunk.isFullyGenerated` and `structureStarts` after skipping unneeded block data; it does not
repeat region/chunk reads or apply its own chunk-status or placement rules. Structure-center
X/Z coordinates use the same public single-axis conversion without inventing a height.
CLI item and text searches share inventory-plus-equipment selection. `find`, `text` and `creatures`
read region files one at a time, ordered by region coordinates, each region's terrain file before its
entity file, so a damaged one doesn't hide the other. ChunkseeKit's existing readers own item and
region formats.
CLI folder discovery consumes `Dimension.readRegionFiles`; the library alone decides whether
a folder listing is complete. Commands retain output from readable folders and dimensions,
then report unavailable folders on stderr and exit nonzero, along with player and map files that
`World.readPlayers` and `World.readMapItems` couldn't read. All but `portals` report a region file whose
name Minecraft wouldn't write, such as `r.01.0.mca`, the same way and don't read it. Missing or empty
folders remain successful. What happens to a listed region file that can't be opened depends on the
command:

- `time`, `structures`, `poi`, `creatures`, `find` and `text` open the listed file itself, through
  `RegionFile`'s own readers, so it isn't taken for an empty region. They print what the other files
  hold, then report it on stderr by dimension, folder and file name, and exit nonzero.
- `scan` also opens the listed file itself. It counts the error in that dimension's totals on stdout.
- `summary` counts listed files without opening them.
- `portals` reads through `Dimension.netherPortals()`, which looks each region up by its coordinates.

Portal listings keep the readable side and leave its destination unknown
when the other side's folder is unavailable; they do not predict creation from failed discovery.
`Dimension.netherPortals()` owns the POI read loop and throws `CocoaError.Code.fileReadUnknown`
with the POI folder's `filePath` on discovery failure. The CLI collects only that error;
individual region errors continue to propagate through the library's throwing method.
Individual malformed records are still skipped.
CLI scan totals use `PalettedContainer.paletteCounts()` directly over packed data rather than
expand an array of every block index before counting.
`NetherPortal.destination`, link and roundTrip require resolved dimension types and saved border
facts. DimensionType.coordinateScale is independently optional, validated with generated codec
bounds; runtime jar/folder/ZIP/inline values own every scale. Portal coordinates use source/target
scale, the destination border's current saved size, the game's clamp margin and floor conversion.
The same border bounds exclude candidate portals outside the border. Code-only pairing/search
radii and border limits/default size come from Scripts/GameFacts; any non-Nether dimension routes
to the Nether, and the return routes to the Overworld. Unknown outward facts return nil; a known
outward link with unavailable return facts is retained by RoundTrip.returnUnknown. Empty source
portal arrays cannot trap link prediction. The CLI accepts an optional game jar and uses the same
public context. See #228. POI grouping, core region/chunk reads and serialized caches are unchanged.
Predictions do not know later border movement, live portal-block validity or creation terrain.

`Dimension.scan(region:options:)` owns the combined terrain/entity/POI traversal and returns
`RegionFacts`. Each present chunk payload is decoded once using the shared format readers.
`NormalizedChunk` owns its immutable interpretation: `ChunkRecords` supplies independent saved
records, and `TerrainChunkInput` supplies layout/palette upgrades for terrain validation. The
combined scan does not prepare a second block-entity projection for its terrain-only `Chunk`.
Container and creature projections share flattened, upgraded entity records, and public `Chunk`
values retain their block-entity identities for repeated lookups. Records-only queries request
only their needed upgrades; signs keep saved identity/position while sharing upgraded text, and
sign/spawner-only reads avoid walking unrelated inventories. `SavedChunkFields` owns root/Level selection, including existing
field-specific malformed-input precedence. Raw NBT APIs and saved files remain unchanged.
The #360 contents cleanup uses one shared records-only traversal for `Dimension.containers`
and `Dimension.contents`; only the latter constructs signs. `RegionContents` retains containers
and signs, while its unused named-creature and spawner projections are removed. The full
`Dimension.scan` still returns every creature and spawner in `RegionFacts`; those readers, cached
facts and interpretation contracts remain unchanged. Both selective queries retain embedded and
separate entity inventories and the same format upgrades, ordering and file-error handling.
The #314 ownership change added no supported format or numeric conversion. The #316 field-codec
audit in foundation step 4a establishes each game's reader before changing a field family.
Typed terrain facts expose the explicitly requested used-biome membership, a middle-column
biome sample. Block counting has its own terrain-only pass. The compact projection does not retain
heightmaps or generation metadata. Surface sampling still uses WORLD_SURFACE and the shared
actual-height/fallback behavior. Incomplete generation contributes readable totals and independent
saved records, with no empty terrain entry. Unsupported numeric chunks still contribute inhabited
time and legacy totals. Missing files are empty; unreadable individual chunks are skipped, while
file-open failures/cancellation throw instead of returning a cacheable partial value.
StructureFacts retains the full start's bounds before filtering its requested pieces; raw
StructureStart and Chunk APIs remain intact. Biome and structure-piece selections are explicit
RegionScanOptions inputs, with nil/all distinct from empty, and both enter persisted identities.
The unused unreadable-format counters and dimension-wide structures/creatures arrays are removed
explicitly; their per-region contributions remain. These removals are part of the
revision-36 cache work (#359). Block counts and their requested IDs are removed from
RegionScanOptions, TerrainChunkFacts and the core index; the independent RegionBlockCounts
path owns them. No task scheduling is introduced here. The revision in
`RegionFacts.interpretationVersion` must increase whenever a fact reader changes meaning.
Its typed `InterpretationVersion` also includes the release tool's generated-fact digest
and `Chunk.interpretationVersion`, so terrain changes invalidate dependent scans without a copied
counter. The complete value is stored in the archive and checked on decode. Old integer envelopes
are rejected. This #312 change intentionally replaces the public integer API; it changes
no chunk/region traversal or decoded fact. `Chunk`, `MonsterSpawnLight` and `GameAssets`
publish the other interpretation contracts beside their readers. They cover
terrain/surface, saved light and its light check, and resource-derived materials/colors
(including saved-map colors). Light also includes the terrain dependency. Each
handwritten revision covers only its owner's interpretation. Generated digests come from
the single GameFacts entrypoint, whose explicit per-output domain coverage fails for an
unclassified new production file. Proof/provenance changes do not retire caches; changes to
covered production output do. Exact source bytes are hashed, so formatting can conservatively
retire a cache too. No release number, runtime UUID or randomized hash is an identity.
Consumers retain whole interpretation values plus their actual inputs. `RegionScanOptions`, `MonsterSpawnLight`,
`BiomeDefinition` and `MapItem` supply Hashable and Encodable conformances for whole-value keys;
they do not gain a new Decodable contract. `InterpretationKey.identity(of:)` is the single owner
of persisted SHA-256 identities and canonical binary property-list encoding. It explicitly sorts
keyed entries into ordered arrays and tags scalar values, independently of the writer's dictionary order.
Consumers call it once per immutable catalog publication and never configure their own encoder.
RegionScanOptions sorts its biome and structure-piece ID sets when encoding; nil and empty filters remain distinct.
Enchantment definitions are resolved from typed health inputs after reading, so they no longer
participate in the region scan or its persisted identity.
Region and count archives explicitly sort their palette/coverage ID sets.
Custom Encodable inputs define their own unordered collection encoding; ordered arrays stay ordered.
The canonical property-list tree encloses top-level scalars and distinguishes nil, text, booleans
and numbers. Corresponding Float/Double non-finite inputs agree; all NaN payloads normalize, and
ordered arrays retain their order. This new encoding retires previous JSON-based identities once.
Encoding errors throw instead of sharing a fallback identity. InterpretationOutputTests ties fixed
terrain, light, region-archive and resolved-asset output digests to each complete frozen contract,
including its owning reader revision and generated/dependent identities. Changed covered output
fails until a new reviewed contract/baseline is recorded; retain previous entries and never replace
an old contract's digest. Generated/dependent changes need no copied reader-counter bump.
Reader and generated-source identity checks cover invalidation and reuse, but unexercised
decoder paths still require independent review of the version contract.
InterpretationSourceTests also requires a reviewed source snapshot for the complete region-facts
contract. It fingerprints nonhidden files in the core-library and CZlib source roots plus Package.swift,
so a changed reader, added file or changed dependency declaration cannot rely only on fixtures
that happen not to exercise it. This is deliberately conservative: unrelated core edits also
request review. Hidden Finder/editor files are skipped because they are not package sources.
It changes no runtime cache identity and does not decide whether meaning changed.
Retain earlier source snapshots, and add a reviewed entry after a contract revision changes too.
A new snapshot may keep the same contract only when independent
review establishes unchanged interpretation; a meaning change still requires the owning revision
and the existing output-baseline review. Tests, documentation and provenance outside those source
roots do not affect the fingerprint. This first source-review gate covers region facts; it does
not replace the terrain, light or asset contracts or their fixed-output tests.
The #320 numeric-output fixtures also bind the captured SavedNumericSample inputs to those
contracts. Terrain covers coordinates, section/surface/biome access, saved times and light
validity; light covers both spawn-light rules through all four selective-read profiles; region
output comes from a real scan followed by archive decoding. Missing/nonnumeric fields, root/Level
precedence, and inhabited time beside malformed or unsupported terrain remain in these fixed
inputs. The original ordinary-output fixtures and their baselines are retained. These new
fixtures cover the declared cached chunk primitive families from #316, not every possible saved
field or the uncached player projections. Their baseline meanings come from captured game
results and the already-declared fixture contracts, never from recomputing numeric conversions
in another reader. Extending the input matrix is a new fixture baseline, not a reason to replace
an old contract's output digest.
The versioned envelope is the new Codable boundary, with options and dimension/region identity;
consumers also key all three file fingerprints and their own transform version. Older model
conformances remain source-compatible until separately migrated. The API is available since v0.30.0.

The #316 chunk-field correction uses the following declared readers in
`SerializableChunkData.parse`. Its `CompoundTag` numeric getters accept all six numeric tags;
they do not use the `Codec`/`NbtOps` boxed-number conversions. `NBTNumber` owns both families.

| Saved field | Game reader | Saved-data result |
|---|---|---|
| `xPos`, `zPos` | `CompoundTag.getIntOr` | Signed 32-bit conversion, widened to public `Int`; missing/nonnumeric required coordinates still fail |
| Section `Y` | `CompoundTag.getByteOr` | Signed byte conversion, widened to the section index; missing/nonnumeric section identity still fails |
| `LastUpdate`, `InhabitedTime` | `CompoundTag.getLongOr` | Signed 64-bit conversion; missing/nonnumeric saved metadata stays optional |
| `isLightOn` | `CompoundTag.getBooleanOr` | Converted byte differs from zero; missing/nonnumeric/skipped flags remain false |

Floating int/byte reads floor before JVM saturation and narrowing. Long reads truncate Float
but floor Double; NaN converts to zero, and out-of-range floating values saturate before any
byte narrowing. Integral long reads remain exact. This does not substitute the game's zero
fallback for missing saved coordinates or time metadata. `SavedChunkFields` retains its
root/Level fallback, independent inhabited-time reads survive bad terrain, and normalized
terrain retains its established Level merge precedence. Raw NBT and existing `javaInt`/`javaFloat`
codec meanings stay unchanged. DataVersion/yPos, older layout fixers' own field reads, and other
field families remain separate audit work, not evidence for blanket accessor replacement.

The field declarations and conversions are backed by retained official bytecode and 190
saved named-root inputs through real `NbtIo`, `CompoundTag`, `TagValueInput` and `NbtOps` readers
on #316. `SavedNumericSample` preserves all 180 numeric outcomes with source/input/result
hashes; public chunk, light, column and combined-region tests consume them. Missing/nonnumeric
cases, wrapped precedence and selective-read policy have separate coverage. Terrain revision 2
invalidates coordinates/sections/light validity; region-facts revision 30 covers its independent
inhabited-time interpretation. Light inherits the changed terrain identity without a copied
revision bump. Generated facts and the asset contract do not change. Required build/tests,
paired copied-world timing and independent review remain the publication gates for this slice.

The #316 player-progress correction declares five directly assigned saved fields:

| Saved field | Game reader | Saved-data result |
|---|---|---|
| `foodLevel` | `FoodData.readAdditionalSaveData` → `ValueInput.getIntOr` | Primitive signed 32-bit conversion, widened to public `Int` |
| `XpLevel`, `XpTotal` | `Player.readAdditionalSaveData` → `ValueInput.getIntOr` | The same primitive integer conversion |
| `foodSaturationLevel`, `XpP` | The respective methods above → `ValueInput.getFloatOr` | Direct game Float conversion, then widened to public `Double` |

These reads assign their fields without a range clamp. Missing/nonnumeric saved values stay
nil instead of acquiring Minecraft's load defaults. The existing `compoundInt` and `javaFloat`
adapters own the conversions; the completed game-reader matrix proves the primitive/codec
Float agreement, including direct integer rounding and input-zero canonicalization.
`SavedNumericSample` retains the captured int/byte/long/boolean/Float results. Public PlayerInfo
and compressed World.players file tests cover those results, independent missing fields,
unclamped saved values and unchanged raw bytes. Health projection,
mode, position and DataVersion remain separate field audit work. These five player metadata
values are not part of RegionFacts, terrain, light or asset archives; no cache contract changes.

The #316 selected-slot correction follows `Player.readAdditionalSaveData`:
`SelectedItemSlot` uses `ValueInput.getIntOr`, then `Inventory.setSelectedSlot` accepts only
the hotbar range. `PlayerInfo.selectedSlot` owns the shared primitive-int conversion and range
validation, reusing `PlayerInventorySection.hotbar`; `mainHandItem` consumes that validated
selection. Missing/nonnumeric/out-of-range selections stay unavailable without suppressing
independent player facts. Explicit saved main-hand equipment retains precedence. Public and
compressed-world tests cover the captured numeric inputs, all valid slots, slot-dependent
equipment/health, partial readability and unchanged bytes. These are uncached player projections;
the RegionFacts, terrain, light and asset interpretation contracts remain unchanged.

`ItemContainer.lootTable` retains the saved table ID for unopened-loot presentation, including
chest minecarts; readers keep the existing sealed-loot and empty-container behavior. RegionFacts
interpretation version 2 forced older cached regions to be reread for the new field. The API is
available since v0.31.0; see fahlman/Chunksee#122.

`ItemContainer.uuid` retains the optional saved identity of entity containers through the shared
`NBT.uuid` reader. Fixed block containers have no entity identity, and missing or unreadable IDs
remain nil. Colocated minecarts stay distinct and moving a cart does not change its saved UUID.
Standalone older container archives still decode; RegionFacts interpretation version 3 requires
cached regions to be reread. Available since v0.34.0; see fahlman/Chunksee#122.

The library only reads world files. Apart from the NBT writer, which tests and tools use to
build fixtures, it never writes into a world folder.
NBT reading and skipped-field traversal use recursive descent for depths below 64, then explicit
parent stacks with a local active container. Both traversals share scalar decoding, list headers,
compound entries, skip rules and depth checks. Skipping constructs no retained values. The existing
512-tag nesting bound counts the root at zero; valid depth 511 remains readable on worker
threads, and depth 512 throws nestingTooDeep. Skipped payloads retain their prior bounds and
structural validation without constructing NBT values or decoding skipped strings. Bulk array
reads and in-place accumulation remain shared by ordinary world, region and saved-data readers.

The NBT writer traverses with one explicit continuation per enclosing container, avoiding
recursive writer calls on worker-thread stacks. Compound keys remain sorted and all binary
encodings are unchanged. Its nonthrowing API imposes no fixed nesting bound; the reader's
independent limit still rejects tag depth 512 or greater, counting the root as depth zero.
Regression coverage includes 200 saved passenger pairs and compound chains beyond that limit.

`GameRule.wanderingTraderSpawning.value(in:)` looks up the current or legacy saved identifier
in the existing `World.gameRules()` dictionary. It accepts explicit Boolean values only, gives
the current ID precedence, and leaves missing/malformed values unknown. Other namespaces and
display labels do not identify this rule. The raw dictionary API stays unchanged. Available since
v0.32.0.

`Dimension.regionURL(_:x:z:)` owns the `r.x.z.mca` filename under terrain/entities/POI.
It accepts region coordinates and returns the path without opening or requiring a file. `region(_:x:z:)`
uses it and keeps missing-file (`nil`) and read-error behavior; clients need not reproduce filenames.

`Dimension.readRegionFiles` returns sorted files and whether discovery completed for that
individual folder. Missing and empty folders succeed; permission and other listing failures
cannot establish deletion. The existing `regionFiles` convenience API returns the same files
without status. Refreshing clients retain previous contributions when discovery is incomplete.
This #363 API changes no saved facts or cache interpretation.

The same listing has `externalChunkFiles`: the `c.<x>.<z>.mcc` files in that folder, by region. The game puts
a chunk there when it is too large for its region file. It then writes the region file first and moves the
external file into place second, and a restored backup may replace only one of them. A cache of a
region therefore depends on both, and `RegionFile.region(ofFileNamed:)` gives the region for either
name, for clients that watch a folder. Only the exact names Minecraft uses count there; `parseCoordinates`
and the folder listing also take other spellings of the numbers, such as `r.01.0.mca`. A file that
no chunk uses any more is still listed, which can cost a cache one needless refresh.

`Dimension.forEachChunk` exposes a synchronous, throwing visit without retaining a decoded NBT
array. Missing regions are empty, damaged chunks are skipped, and opening/callback errors
propagate. `Chunk.inhabitedTime(in:)` owns the current root/legacy `Level` metadata fallback,
shared with Chunk and the regional time reader. It does not decode legacy terrain or change
the hold on #38.

`PackedLongs` owns the non-straddling packed-long traversal used by palettes and heightmaps.
`ChunkSection.blockIndex(x:y:z:)` exposes the existing YZX section-index owner for batched
consumers. Blocks, per-block biomes and lights call it too. Coordinates retain the existing
0–15 wrapping; the inlinable public body lets a renderer share the rule in its inner loop.
Available since v0.36.0. Reader/cache meaning is unchanged. `Chunk.heightmap(_:)` infers only a
unique width from stored length; ambiguous maps require `heightmap(_:height:)` with the dimension's
actual build height. Both return first-free-block absolute Y. Invalid context or overflowing
coordinates are unavailable; no legacy terrain support is added.

`Chunk.surfaceY(x:z:height:)` and the internal `surfaceHeights(height:)` test convenience share
the WORLD_SURFACE reader and actual-block fallback. Surface means the highest non-air block,
including plants and water,
matching 26.3 Heightmap.Types/NOT_AIR; MOTION_BLOCKING is not an equivalent fallback. Empty
columns remain unavailable. Single-column reads inspect only that column; batched reads unpack
each reached nonuniform section once. RegionScan uses the same owner for its surface biome
sample while preserving explicit-Y sampling. RegionFacts interpretation version 4 invalidates
older sampled biomes, which could use a section top or an unused palette entry without a real
surface. Available since v0.39.0. Colors, water shading, roof-view selection and the held
cave-biome rule are unchanged here. `Chunk.forEachColumnRun(from:_:)`, available since
v0.40.0, shares that fallback traversal with surface queries. It visits all
columns from the shared surface rule or an explicit Y, emitting
uniform-section spans and individual nonuniform blocks with their original section/palette
references. Missing sections remain gaps; invalid references cannot establish a surface.
Callers stop each column independently, while each reached nonuniform section is unpacked once.
Single-column surface queries retain direct lookups without unpacking the whole section.
Checked Y arithmetic, heightmap starts and section/column iteration belong here; colors, water
shading and roof hiding stay in the app. See #51 and fahlman/Chunksee#354. No existing
surface or cache interpretation changes. `BlockState.isAir` is an optional flag
generated from BlockState.isAir and verified against Heightmap.NOT_AIR for every
registered state. The runtime air tag cannot replace that code flag: changing its
membership does not change the game's surface predicate. Identifier still owns
namespace aliases; unknown block code returns nil while raw IDs remain unchanged. Traversal and
CLI skip only known air, preserving unfamiliar readable states as surface candidates. The
public Bool changed to Bool?. Current surface results and serialized facts remain
unchanged. RegionFacts interpretation version 5 invalidates cached surface samples
that treated valid short air names as solid blocks. The CLI's air-only section filter uses this
same classification. ItemStack uses Identifier for the empty `minecraft:air` item too, including
nested inventories, while retaining other raw IDs. Interpretation version 6 invalidates cached
item reads with the old literal-only rule. No public API or serialized shape changes.

World-level saved data and per-dimension world-border/dragon records share the internal
World.readSavedData path/existence/NBT reader. Public World.savedData retains namespaced-first
and flat-file fallback. A dimension's border also has both: DimensionStorageFileFix moves each
dimension's flat `data/world_border.dat`, which the releases just before 26.1 wrote, without changing
it. The dragon record was never flat, so it keeps modern-only lookup. Both keep their level.dat
fallback, where one border is shared by every dimension. LevelDatToSavedDataFileFix divides its center
by 8 for the Nether and leaves its size alone; the generator reads that divisor (checked in 26.4).

`World.isSlimeChunk(x:z:seed:)` owns Java Edition's chunk classification for the slime overlay.
It accepts Int32 chunk coordinates and an Int64 seed; seed mixing and the 48-bit bounded random
draw preserve the game's overflow/rejection semantics. Verified against the official 26.3
client, including an explicitly constructed rejection case. Spawn conditions remain separate.
The app uses World.seed() and this public rule, available starting in v0.29.0.
World.seed() reads world_gen_settings.dat, then level.dat's WorldGenSettings, then RandomSeed, where
worlds from before 1.16 keep it. WorldGenSettingsFix moves that value unchanged on upgrade (checked in 26.4).

Modern world spawn and player death/respawn share `SavedBlockLocation`'s paired string-dimension
and integer-array position reader. World-spawn fields become available together; a partial modern
record never gains an inferred Overworld dimension. The existing dimension-tag normalization is
shared by player/map locations through an internal NBT accessor; legacy XYZ/number rules stay intact.

`SavedDate` owns Mojang's saved timestamp grammar for UserCache and AdvancementProgress. Its
private DateFormatter is fully configured once and never mutated by readers. Apple documents
modern DateFormatter as thread safe on 64-bit macOS, covering this Mac-only macOS 27 target:
https://developer.apple.com/documentation/foundation/dateformatter. No custom unchecked-concurrency
annotation or additional lock is used.

RegionFacts interpretation 40 adds End portal frames, End portal blocks and End gateways
(fahlman/Chunksee#32). Frames and portal blocks come from the saved palettes, gateways from their block
entities, and nothing is computed from the game's placement formulas. A scan unpacks block positions only
in chunks read after a portal block's name appears in the region's palettes. A name without a namespace is
the game's own, as Minecraft reads it; `paletteBlockIDs` keeps the saved text. A gateway's exit is nil when
it's missing or can't be read, so nil doesn't say whether the gateway was used. Clients group frames into
portals, because one can cross a region's edge. EnderDragonFight.exitPortal is the location the game saved.

`BackedUpFile` owns the game's own backups of `level.dat` and player files, for opening a world, listing
worlds and reading players. The game keeps the previous save as `<name>_old` and reads it when the
current file is missing or damaged: `LevelStorageAccess.getUnfixedDataTagWithFallback` and
`PlayerDataStorage.load`, checked in 26.4. `LevelStorageSource.findLevelCandidates` lists a world that has
either file. A copy counts only once its own reader accepts it: a player must be a compound, which the
game's `NbtIo.read` requires too, and a world must also have a `Data` compound. The game takes a missing
`Data` for an empty one and never tries the backup; Kit reports such a world as damaged, so it tries the backup
first. With no usable player file, `players()`, `readPlayers()` and `playerData(_:)` use the player that
an older singleplayer world embeds in `level.dat`. A player read from the backup reports that copy's
date in `lastSaved`. `World.readPlayers` says which players had no usable copy, which folder was listed
and whether it could be; `FolderListing` owns the rule that only a missing folder is an empty one, for
regions, maps and players. `URL.isMissing` owns what missing means: a file in a folder's place, a link
whose target is gone and a path that may not be searched aren't. So the folders that older games used
(`playerdata`, `region`, `DIM-1`, `DIM1`) are read only when the current one is really missing, never
when it's blocked. A player is read by the name in the listing, since a rebuilt lowercase name can miss
a file on a volume that tells upper and lower case apart. A listed player whose file isn't found stays
unresolved. Kit repairs nothing; the game renames the damaged file itself. No regional fact or cached
output changes.
