# Index library

ChunkseeIndex: world catalogs, block counts, deposits, totals and searches. Part of the project's
[repository instructions](../REPO_AGENTS.md): what is written here is still a rule.

`ChunkseeIndex.BiomeArea.connected(in:)` owns edge-connected biome grouping, representative-member
selection and exposed chunk sides. It preserves every area and ignores unmappable chunk origins.
This pure aggregation takes chosen biome membership; file reads, surface/cave policy, display
names, colors and drawing paths stay outside it. Membership and boundary discovery share one walk.
This additive API is available in v0.42.0; app adoption is tracked on fahlman/Chunksee#383 and #214.
It changes no save reader, cache interpretation or held cave-biome rule.

`ChunkseeIndex.PointIndex` owns immutable region buckets and broad point-candidate lookup, using
the core checked coordinate conversion and region size. Results preserve input order and retain
unbucketable entries for the client's final checks; unusable bounds return the full snapshot.
Sparse queries inspect occupied buckets instead of enumerating huge empty ranges. This is the
app's existing PointMarkers lookup, with viewport conversion, precise geometry, visibility and
presentation kept outside the library. The additive API is available in v0.43.0; app adoption is
tracked on fahlman/Chunksee#384 and #214. It adds no reader, cache or task owner.

`ChunkseeIndex.SearchQuery` owns the app's existing category-prefix parsing and all-word matching.
Recognized prefixes ignore case and trim horizontal whitespace; unknown prefixes stay literal.
Its explicit phrase initializer preserves the CLI's contiguous, case-insensitive `find`/`text`
queries, including spaces and colons. Both forms share one substring matcher. The CLI consumes
that owner; app names, prompts, symbols, category membership and result formatting remain outside
the library. This additive API is available in v0.44.0 and adopted by fahlman/Chunksee#385.
Retained world-index state and typed result aggregation remain separate work on fahlman/Chunksee#214.

`ChunkseeIndex.NotableBlock` is a tag or direct-block identity, not a fixed ore enum.
Its Catalog consumes the composed `minecraft:ores` entries exposed by GameTag, retaining
immediate effective tag groups and direct members, including pack additions and replacements.
GameTag.entries reuses ResourceTagReader's existing composition, nesting, optional-reference,
cycle and budget rules; flattened members remain available to existing consumers. No second
resource reader or ore list is introduced. The explicit product exceptions remain Nether Gold,
ancient debris, spawners, trial spawners and budding amethyst. Nether Gold is excluded from
other groups. Empty tags remain distinct from unavailable definitions. Labels stay client-owned:
pack `tag.` names or GameNames readable IDs for tags, ordinary block names for direct members.

`Dimension.countBlocks(region:matching:)` owns the independent terrain-only pass. It uses the
existing normalized chunk/palette counter, skips partial-generation chunks, and does not read
entity/POI files, containers, biomes, structures or heightmaps. Missing terrain is empty;
damaged and unsupported individual chunks are skipped through the same visitor/terrain policy
as the core scan, preserving readable neighbors. File-opening errors and cancellation throw.
Requested-ID coverage describes the readable, supported chunks in that source file. Its
RegionBlockCounts property-list archive owns per-ID counts, section-height bounds, requested-ID
coverage and a separate interpretation (revision 1, depending on the whole terrain contract).
It declares no additional generated facts; those belong to the terrain dependency. Clients add
their existing terrain file-stamp primitive to cache identity, not a second staleness rule.
InterpretationSourceTests requires independently reviewed entries for both regionFacts and
blockCounts after every core-source change. InterpretationOutputTests also keeps a count archive
witness with readable, legacy, damaged and partial-generation neighbors.

`ChunkseeIndex.BlockCountIndex` retains raw counts independently of core RegionIndex and
DimensionIndex. Query-time catalogs regroup known IDs without file reads; requested new IDs
require coverage before completion. Unsearched, completed empty, failed and completed counts
remain distinct; failures/invalidation retain last good values without claiming fresh coverage.
Deletion removes contributions. Clients own file stamps, source/task lifetimes and scheduling.
BlockSearchOrigin owns finite X/Z distance and occupied-region ring ordering. nearestDeposits
ranks by chunk-center distance before the client limit, with chunk X/Z and group ID tie breaks.
matchingDeposits returns both that nearest list and the full matching chunk/group-row total
from one grouping pass. Nonpositive limits return only the total; nearestDeposits keeps its
existing empty-list behavior. Totals describe currently retained counts, including last-good
values after a failed refresh, not an estimate for unsearched regions.
Both query methods are synchronous throwing operations, following Kit's reader convention.
They check task cancellation between chunks, throughout ranking and for every row copied into the
result. Cancellation never returns a partial total or nearest list. One query resolves each saved ID
to its requested groups once and finds a group's row in the current chunk by its rank. The ranking
buffer holds at most twice a positive limit; a nonpositive limit skips ranking but still groups every
chunk for the total. Beside that buffer, a query holds the current chunk's groups, one slot per
catalog group and one entry per distinct saved ID. NotableBlock.DepositGrouping is the one combining
rule, shared with Deposit.grouped. Grouped results are not kept between queries, so changed counts,
tags or packs have nothing extra to invalidate.
Callers must use `try`; the previously nonthrowing signatures are removed. A single internal
implementation accepts a check only to support deterministic cancellation tests. No raw counts,
saved-fact interpretation or cache archive changes. Task scheduling and cancellation stay with
the client. App adoption is required for the warm-search failure in fahlman/Chunksee#586 and
fahlman/ChunkseeKit#372.
Raw counts are shared; origin and grouping are query inputs, so windows order independently.
The app owns captured-player/fixed-map-center lifetime and the main-index-first background pass.
The compact count APIs were released in the single 0.90.0 #359/#576/#581 cache revision.
The additive query-total result changes no saved-fact interpretation or cache contract.

`ChunkseeIndex.RegionIndex` retains compact typed contributions; `DimensionIndex` owns replacement,
failed-read retention, selected deletion and complete cross-region aggregates. Its public
regionsToRead method supplies the read set for both the client scheduler and updating. The first
pass always covers all available regions; a completed empty/failed pass is distinct from never-read.
A broad pass removes
all unavailable regions; a partial pass preserves unselected contributions. Replacements must match
the dimension, selected/available coordinates, explicit cave-membership set. Empty successful
reads clear old values; an omitted available replacement retains them. Region traversal is X then Z;
native marker sort/presentation remains a client concern. Portal and biome joins happen after all
retained contributions are combined. Heightmaps and inhabited-time grids are not retained.
Every saved mob with a supported map location is retained, including ordinary unnamed/unowned
and custom types. These are in-memory values, with no persistence or file/task owner.

`CreatureEntry` owns the villager > owned pet > named > ordinary mob category precedence, stable
UUID/fallback identity and checked location eligibility through core BlockPosition.mapCoordinates
(floored X/Z fit Int32, supplied Y fits Int, unknown Y stays nil). Native map navigation and creature
eligibility share this public helper; it does not enforce the game world border.
The CLI uses `CreatureEntry.Group.group(for:)` for its existing special-category individual listings,
including unnamed villagers, without applying the map's location filter: text listings retain records
with unknown positions. Ordinary mobs remain in its per-type totals.
Player-carried shoulder pets remain a client projection; totals include every decoded creature.
The #276 extension adds the public `Group.mob` case and makes `Group.group(for:)` nonoptional;
both require a minor release and client adoption. Existing named/pet/villager raw values remain
unchanged for settings; the new raw value is mob. The creature search filter includes all groups;
pet/villager/trade filters keep their existing scope. Names, colors, symbols and
player-carried projections remain in the app. The additive region/dimension APIs are available in v0.46.0;
separate app adoption on fahlman/Chunksee#214 will remove its matching rules and retain cached native
marker projections for unchanged regions. Background-work scheduling and canceled-publication
guards remain app-owned. Tests use real synthetic scans, including cross-region joins and incremental
versus complete reads. No renderer, scan-ID, cave-membership or RegionFacts version change.

The palette-catalog extension adds `paletteBlockIDs` to RegionFacts, RegionIndex and DimensionIndex
for fahlman/Chunksee#365. Core collects the declared IDs from fully generated chunks' typed palettes
inside the existing section walk, regardless of the deposit-count filter. Unused palette entries
are included; this is a catalog, not evidence of occupancy. No second chunk decode or block traversal
is added. The regional set is retained compactly and dimension aggregation unions the retained
contributions, so successful replacement/deletion removes stale names while failed reads preserve
them. RegionFacts interpretation version 7 rejects older catalog-less archives. This additive API
is unreleased; app adoption follows its dependency release and keeps presentation/filter policy
outside the library.

`WorldIndex<Dimension>` owns the dimension-keyed world snapshot and its typed Placed/all enumeration.
The generic payload lets clients keep native projections with their shared facts, without a second
world catalog or UI imports here. Matching values in different dimensions remain separate records;
member order is preserved and dimension order is unspecified. Dictionary value semantics retain
earlier snapshots when a later one replaces a dimension. The app's reader catalog, background tasks,
cancellation and publication stay app-owned. This additive API is available in v0.47.0; app adoption and
remaining typed search-result work are tracked on fahlman/Chunksee#214.

`ItemTotals<Key>` owns matching-stack quantities, using the core ItemStack.allItems traversal for
nested contents. The caller supplies its predicate and grouping identity; searchable fields,
localized labels, ordering and output remain client-owned. CLI find uses its existing custom-name
or saved-ID key; StoredItemTotal uses saved IDs and keeps outer-container counts. A matching
zero-count stack remains a result. This additive API is available in v0.47.0; app adoption follows the
release on fahlman/Chunksee#214. No reader, inventory selection or cache meaning changes.

SearchSelection owns inventory-plus-saved-equipment inputs, saved book/sign search fields and
creature-filter membership. The CLI consumes PlayerInfo.searchableInventory, BookContent.searchText
and Sign.searchLines from this module. Saved whitespace and line boundaries remain significant.
The old WorldIndex.richestDeposits, DimensionIndex.ChunkDeposit/blocks and RegionIndex.blocks
APIs are removed in the unreleased cache revision; BlockCountIndex owns nearest selection.
