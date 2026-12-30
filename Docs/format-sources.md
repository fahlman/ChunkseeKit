# Format sources

Older-save upgrades, languages, text, JSON numbers and the release generator. Part of the project's
[repository instructions](../REPO_AGENTS.md): what is written here is still a rule.

`SaveDataUpgrade` owns in-memory block, item, biome and namespaced entity/block-entity identifier renames from the ordered
Minecraft fixers extracted by Scripts/GameFacts. Chunk palettes, block/entity containers,
creature equipment/trades and player inventories use the same owner before typed interpretation.
Nested item contents and pot decorations retain their formats while their item names change.
Named legacy items first use the game's saved-Damage identity conversion and original bed
default, so earlier meanings are resolved before later aliases. Numeric item tags first use
ItemIdFix's generated meanings and unknown-number fallback, with the shared Java numeric codec.
Its generated boundary controls the rewrite without excluding any readable records. All item
entry points share it, including nested stacks; malformed nonnumeric IDs stay unchanged.
RegionFacts interpretation 25 invalidates cached omissions of these items. Complete-game
ordinary-item/player proofs supplement every numeric table entry's actual boundary proof.
Field-sensitive potion/spawn-egg/banner conversions and numeric blocks remain on #255.
Raw NBT, RegionFile and World.playerData remain unchanged, and no save is written. Standalone
item callers can supply their containing file's version through ItemStack.init(_:dataVersion:);
the existing initializer consumes an already interpreted value. Missing DataVersion means -1;
current/newer records return before traversing or allocating rename state. Each step applies once,
and only later steps can rename its result again. Old records share immutable plans for the finite
generated change boundaries; arbitrary saved versions do not grow a cache or rebuild dictionaries.
Unrelated text, custom tags, malformed fields,
unknown names and properties are preserved. Traversal uses an explicit stack for nested contents.
Embedded level players use their own version, as LevelDatToSavedDataFileFix does, rather than
inheriting the surrounding level's version. Entity aliases retain the game's first applicable
input-schema boundary; this limits individual rewrites without filtering readable records.
Entity containers, mobs and spawners share those aliases, including nested item entity data,
spawner potentials and beehive occupants. Player shoulder and root-vehicle creatures keep the
player-file version and each receive one upgrade. The tool compares every input-schema interval
and whole entity-tree/player/item/spawner records against the game's complete fix chain.
Saved attribute and enchantment identities also use this owner. AttributesRenameLegacy and
AttributesRenameFix supply ordered exact aliases; AttributeIdPrefixFix supplies its prefix
rewrites, which work for unfamiliar attribute names without a type inventory. Item modifier
identities, labels, amounts and operations remain intact while their attribute type changes.
Legacy enchantment names follow RenameEnchantmentsFix without changing their levels.
The tool records full PLAYER and ITEM_STACK upgrades before/at each boundary and at the current
release; nested inventories/equipment use their containing file's version once.
RegionFacts interpretation 23 invalidates earlier effect identities, including unpublished 21–22.
Player recipe-book references, advancement IDs and custom-statistic IDs use generated
NamespacedTypeRenameFix, AdvancementsRenameFix (including AdvancementsFix) and StatsRenameFix
rules. Literal advancement-key handling comes from the actual function, including whether it
accepts an omitted namespace. Full PLAYER/ADVANCEMENTS/STATS proofs cover every alias boundary;
recipe order, counts, completion flags/dates, unrelated fields and original files are retained.
Malformed key collisions keep the complete original progress map instead of losing entries or
throwing as the game's advancement fixer can. Furnace recipe-use layouts, other statistics
formats/units and scoreboard criteria remain separate #255/#222 work. This player-only slice
does not change regional facts or their interpretation version.
This API is part of #255; remaining identifier/field changes and numeric flattening
remain separate work on that issue. Pre-namespace
entity IDs stay with their required earlier type splits in the older-entity-format slice.

`SaveDataUpgrade.legacyChunkLayout` normalizes older Level-wrapped named palettes before the
ordinary Chunk reader. Structural word counts identify spanning/padded block indices and
heightmaps. Numeric horizontal/volume biomes use generated ChunkHeightAndBiomeFix meanings and
defaults; status and heightmap aliases come from the actual earlier fixers. ChunkDeleteLightFix
instances supply the later light reset. Full CHUNK proofs cover each supported layout and saved
packing boundary; raw NBT/files remain untouched. Embedded terrain entities share all normal
container/creature/dimension/region queries and retain their file's DataVersion. Modern reads
return from the layout adapter without traversing sections. RegionFacts interpretation 24
invalidates earlier omissions. The additive Dimension.entities(in: Chunk) overload lets the CLI
reuse decoded terrain instead of reading it again; existing callers remain source-compatible.
Single-chunk queries open their region with RegionFile.Reading.neededChunks, which copies the header
and then only the payloads asked for, rather than the entire region per chunk. A save can move a
chunk or give its sectors to another one, so every payload read checks the open file's identity
afterwards and throws RegionError.changedSinceOpened if it moved on; a single-chunk query opens the
region once more. forEachChunk skips a damaged chunk but passes this error on, because the rest of the
region is then unknown; it never restarts, so its caller sees no chunk twice. An external chunk also
needs the region at its path to be the open one. Minecraft's
RegionFile.write replaces that file after the header, so a read between the two can return the same
chunk's previous save, in either mode. Bulk readers keep the default whole-file snapshot. Both share
one reader for payload bounds, external files and compression; neither introduces a cache or assumes
that a world's current version identifies every chunk's format. Terrain inspection is still required
to discover embedded entities when the caller has not supplied complete terrain.
The adapter interprets the saved build range using the actual fixer's no-context path. It does
not invent loader-only dimension/generator context or simulate below-zero terrain generation.
That contextual regeneration metadata, numeric block/item flattening and older field formats
remain on #255. Paired copied-current-world timing is required before publishing this reader change.

`GameAssets.language(_:minecraftDirectory:)` owns reading translation strings for every key
category, with English then requested-locale precedence. The app owns language choice and the
final ID-derived fallback. GameLanguage is an immutable Sendable, Equatable snapshot; equality
compares every effective translation after fallback and key migration, the declared replacement keys,
and the requested language's own declaration, independent of the source
or query history (#292). Clients can retain their snapshot identity across unchanged rereads.
`declaredLanguageCode` exposes the requested files' own `language.code` before key migration,
with the same namespace/indexed-file precedence and without inheriting English's declaration.
It may differ from the resource filename; absent declarations remain nil while readable translations
and per-key English fallback stay available. The app owns interpreting this code as a locale and
choosing a language. This #300 API adds no file reads or parser.
`replacementKey(for:)` exposes the direct old-to-new key declaration from the same bounded
deprecated-translation metadata read. Clients naming older saved identifiers can use that key
explicitly without copying the metadata parser or maintaining a rename list. The query does not
follow chains or promise a translated destination, and the translation subscript keeps its
existing removal/rename semantics. Missing or malformed metadata supplies no replacements.
This #333 API is for fahlman/Chunksee#438; it changes no saved data, region reads,
rendering or interpretation versions. Its subscript returns nil only when no readable
translation remains. The jar supplies language resources across its
namespaces; an optional installation folder supplies the jar version's launcher metadata,
selected asset index and hash-addressed language objects. No installed-version inventory,
download, runtime Java dependency or mutable cache is added. The read-only byte source and
resource containment helpers are shared with the existing resource readers; a query consumes
at most 16 MiB. As IndexedAssetSource does, it follows the current index and hash-named object
files without rejecting readable local text against older launcher download checksums.
The official Language, ClientLanguage, DeprecatedTranslationsInfo and IndexedAssetSource
classes establish JSON primitives, numeric-placeholder normalization, merge order, key migrations
and the launcher object layout. Invalid entries leave other readable translations intact.
Resource-pack layering, argument substitution and text layout are client work. The API is
for #225/fahlman/Chunksee#438; no public API removal or RegionFacts version change.

`GameAssets.languageCodes(minecraftDirectory:)` exposes sorted, deduplicated codes from the
same language-file owner for #300/fahlman/Chunksee#465. It reads bounded jar resources and the
selected version's existing launcher index. An indexed choice requires an openable regular
file within the selected folder and the per-resource size limit; absent objects, directories,
escaping links and invalid hashes are omitted. Listing a readable file does not claim its JSON
translations are valid: the existing language read still applies per-key English fallback.
The deprecated-key rule file is metadata, not a language choice. The app owns matching the
Mac's preferred interface language to these codes. This additive API requires a minor release;
it changes no saved facts, RegionFacts interpretation or renderer cache.

`AdvancementDefinition` reads requested IDs from `data/<namespace>/advancement/` (`advancements/` when the
selected game's own files use that name, #386) through
GameAssets or the world's enabled-pack priority. Its optional title comes from `display.title`,
not an ID-derived language-key convention. Missing or malformed definitions are omitted;
absent, malformed or dynamic titles remain nil without discarding saved advancement progress.
`TextComponent.Content` retains literal/translated components, fallback strings, typed arguments,
arrays and extra siblings under the existing text owner. The client chooses language and performs
substitution/layout; styles and actions are not retained. Keybind, score, selector, NBT and object
components need game context and remain unavailable. Saved NBT strings are always literal.
`SaveDataUpgrade` converts historical JSON-string fields once before the shared interpreter;
plainText renders that content with its existing
translation-key output and formatting-code removal. Explicit type dispatch and malformed-content
handling now also reach saved names/signs/books. RegionFacts interpretation 26 invalidates the old
projections. Paired copied-world timing is also required for this shared saved-reader change.
DisplayInfo, ComponentSerialization and TranslatableContents establish these formats, including
explicit type dispatch and lenient fallback.
`SavedTextUpgrade` owns that historical conversion. Its applicability and earlier name/sign/book
encodings come from actual registered fixes through the single release tool, never hand-entered
version numbers or content catalogs. Only declared fields are visited; custom data and nested
literal strings are not reparsed. Written-book titles remain Filterable strings, while written
pages are components. The shared bounded JSON parser has a separate lenient saved-text entrypoint;
ordinary resource parsing keeps its existing syntax rules. Native numeric kinds and heterogeneous
NBT list wrappers follow JsonOps/NbtOps. Raw file APIs and save bytes remain unchanged.
The NBT `TextComponent.content`/`plainText` contract no longer guesses JSON from a prefix. Callers
with standalone JSON use `content(json:)`; saved records use their containing file's versioned
reader. RegionFacts revision 33 and its generated saved-text digest invalidate earlier
name/sign/book projections. The generated fixtures capture actual text and complete-record fixer
results; public-reader tests cover selective sign reads, full region scans, cached round trips
and unchanged files. Required checks and paired copied-world timing remain release gates.
Reads are bounded to 64 packs, 4,096 requested IDs, 16 MiB per resource, 64 MiB per query,
64 component levels and 65,536 text/argument visits. See #290; saved progress remains unchanged, and
no existing public API is removed.

Text-component JSON retains original number spellings until JsonOps' primitive-number rule can
select an exact Int64, otherwise an exactly representable Float, otherwise Double. The shared
UTF-8 parser builds the value tree directly, retaining number tokens without rewriting the
document. Its explicit container stack preserves Foundation's 512-level limit on concurrency
workers; Foundation still validates escaped strings. Foundation-supported non-UTF-8 text is
decoded to UTF-8 for the same parser. Existing trailing-comma behavior is unchanged; duplicate
members select the last decoded name. JSONSerialization's NSDecimalNumber conversion loses
precision, while a Double-only decoder loses the original
integer/fraction distinction. Standalone JSON and advancement definitions use this adapter;
historical saved JSON uses its separate lenient entrypoint during SaveDataUpgrade. Native NBT retains its integer/Float/Double kind and follows
FloatTag/DoubleTag.load's signed-zero canonicalization. Nonfinite numeric arguments remain
readable, as the game's PRIMITIVE_ARG_CODEC permits; plainText still projects translation keys.
RegionFacts interpretation 27 invalidates earlier saved-text omissions. Existing resource/text
bounds remain, along with StrictJsonParser's numeric token rules and Gson's decimal-scale bound.
Duplicate JSON members select the last, corrected on #297.
Client switches must handle the public Argument.integer and Argument.float enum cases. #296 owns
this correction; copied-world parity/timing is required.

AssetJSON owns that same raw-number adapter for its resource readers. Typed INT fields truncate
decimal fractions toward zero and retain the low 32 bits, matching Gson LazilyParsedNumber and
Codec.INT without losing digits through Foundation or Double. Typed FLOAT fields parse the original
decimal directly as Float; the existing finite-value requirement remains. Strings and booleans
are not numeric fields. Block/item models, colors, timelines, spawn weights, trade providers and
enchantment maximums apply their existing semantic ranges after conversion. The strict game-parser
oracle and public resource fixtures cover signed fractions, overflow, large/exponent values and
Float halfway boundaries. This #295 correction adds no public API and preserves the text primitive
selection and native NBT owners. RegionFacts stays at 27: text results are unchanged, and changed
enchantment snapshots already participate in RegionScanOptions identity. The app must invalidate its
rendered-tile cache because unchanged resource files can now produce different colors/model
selection; other changed resource projections are recomputed. Paired copied-world checks cover the
shared text refactor. The remaining #295 migration routes model face tint/rotation, element light emission,
dimension/noise limits, sea levels and spawn-light providers through that same raw-number owner.
Dimension environment attributes preserve their original number tokens for FLOAT and packed RGB
conversion; their native NBT path now uses the separately verified #316 format adapter. Model vectors and
transforms also parse the original decimal directly as Float. Required field validation still
rejects invalid bounds; malformed optional lighting, time, scale and sea-level fields do not hide
other readable facts. Dimension JSON is parsed once and shared by its projections, including
natural spawns. Public DimensionTime Decodable remains source-compatible. No public API or saved
NBT interpretation changes, and RegionFacts stays at 27. The app must invalidate tile colors,
geometry and dimension-context interpretation again. Native spawn weights remain on #232 and
duplicate JSON keys on #297; this is not a claim that every JSON/NBT number path has migrated.

The #297 JSON member-selection owner replaces an earlier decoded member as it parses, including
escaped-equivalent names and nested objects. Losing values still must be syntactically valid.
All JSON readers retain original number tokens through AssetJSON.Number. The #322 correction
removes the separate Foundation scalar mode: statistic counts and JSON DataVersion use the same
integer conversion as resource fields, while language values use Gson's primitive string form.
Statistic entries and categories are read independently; malformed values do not hide readable
neighbors or unfamiliar identifiers. Legacy numeric counts reach the same conversion after the
game's StatsCounterFix retains them. Missing or unreadable saved DataVersion remains nil, rather
than exposing a load-time fallback as saved metadata. Advancement completion becomes a strict saved
boolean; its existing readable progress and name-upgrade policies are unchanged.

Installed version.json has one reader using the GsonHelper primitive conversions, including
narrowing world_version. GameAssets.Version no longer conforms to Decodable: clients obtain it
from GameAssets.version so a second decoder cannot apply conflicting rules to the same metadata.
Downstream tests that decoded Version directly must instead read a synthetic game
archive. Other Decodable inputs pass through the
same member-selection owner with numeric spelling intact; the iterative
normalizer preserves their declared Decodable contracts without recursive worker-stack growth.
Existing document syntax bounds and resource-reader numeric token limits remain distinct from
conversion; Gson's decimal length/scale limits apply only when a numeric codec consumes a token.
Language values can retain numeric spelling that cannot be converted to an integer. The actual
game readers and public file/archive tests cover fractions, narrowing, exponent limits, invalid
siblings, optional metadata and exact language spelling. GameAssets interpretation revision 2
invalidates older resource-derived results. Chunk and RegionFacts interpretation are unchanged.
Native NBT environment attributes now use the separately verified #316 format adapter described
above; the remaining saved numeric field families still require their own audits on #316.

The supported Unicode encodings share decoded member selection. Only AssetJSON
calls the Foundation JSON readers for game input. RegionFacts interpretation 28 invalidates
legacy JSON sign/book/name facts produced with first-member selection. The app must also invalidate
tiles for changed resource definitions. Native NBT text and numeric types are unchanged.

Scripts/Package.swift holds the release tools, apart from the library's package so that no client
builds them. Neither tool uses the library: a damaged generated file must not stop the tool that
would replace it from building. Scripts/Support owns what they share: checking an installed client
against the launcher's hash, running recorded commands into a new evidence folder, and JSON that
keeps number kinds and member order. Its regenerate-game-facts command is the single release
regeneration entrypoint for code-only facts.
Its current categories are dye IDs/names/texture RGB, mob appearance, enchantment effect
format associations, item model prototype facts, block default properties, spawn-egg and block-item
relationships, saved equipment attachment identities, statistic formatter units, potion-color and health defaults,
absent block-light defaults, saved-map palette colors/brightness, legacy effect/banner identities,
block seed methods, block tints, static special-item
models, fluid identities, upper-face support, air flags, block entity renderer registrations, profession trade-set associations and natural-spawn defaults and non-block rendering definitions. It verifies the installed stable
client's download hash, records tool/output hashes and exact commands, and
uses the official enum methods, entity-class ancestry and full CatType data-fix chain. Generated
entries name their code sources. Registry strings are read directly from saves; no snapshot
tables or runtime Java dependency are added. See Scripts/GameFacts/README.md for commands and
the reproducibility check. EnchantmentEffectComponents' declared generic types and the registered
effect codecs supply format associations; each entry names its class/field. Enchantment names
and definitions are never generated. Unknown new code formats fail generation for inspection.
Other code-fact categories and remaining copied data are still tracked on
#222/#228; this does not claim their migration is complete.

The format knowledge comes from the Minecraft Wiki pages *Java Edition level format*,
*Chunk format* and *Region file format*, checked on 2026-10-09. It was also checked against a
real 26.3 world (data version 5023): 314,171 chunks across three dimensions decoded with no
errors. Version-specific handling is listed in the README's "Format notes" table. A wiki entry
is a claim, so verify it against a real save before relying on it. The 26.4 per-block biome
change is covered by synthetic tests, and one case of it by a world the 26.4 server wrote: a
one-biome section beside a biome boundary
([fahlman/ChunkseeKit#217](https://github.com/fahlman/ChunkseeKit/issues/217#issuecomment-7662701826)).
