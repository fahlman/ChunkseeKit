# Block and item pictures

The game jar's block and item models, textures, tints and fluids. Part of the project's
[repository instructions](../REPO_AGENTS.md): what is written here is still a rule.

`BlockState.tintSource(at:)` owns in-world block-model tint interpretation. The single release
tool extracts actual BlockColors registrations and BlockTintSource.colorInWorld results for
every registered state, including constants, flower indexes, upper-plant biome offsets, stem age
and redstone power. It retains only properties that affect this method; unrelated malformed
fields do not hide known colors. Omitted values use the same generated defaults as block models.
`BlockStateFact` supplies the shared property-key lookup for tints, fluids and upper-face support.
`BlockState.generatedFact(in:)` owns their raw-ID/canonical-alias lookup, also used by the air flag
and block-entity renderer flag. Already-parsed model identifiers stay with `BlockProperties`,
whose shared saved-over-default lookup still supplies every property-dependent reader. The tint
adapter preserves its generated fixed/state representation and missing-index rule; no generated
table, public API or interpretation identity changes in this ownership consolidation.
Known blocks with no source at a nonnegative index return the game's ModelBlockRenderer
missing-source result (white, preserving cherry/pale-oak texture colors). Unknown code behavior,
malformed color-driving values and negative indexes remain unavailable. These facts apply across
versions; they do not establish block existence or picture availability. The former game-version
argument is removed, an intentional breaking API change for fahlman/Chunksee#431's adoption.
Particle and item colors are distinct. Water/bubble block-model tints are white; fluid water
uses the biome's water color directly. `BiomeDefinition.color` resolves the four biome color
kinds, including overrides, climate clamping, dark-forest adjustment and position-dependent
swamp grass. The caller supplies a decoded colormap pixel; no image decoding or artwork is added.
The additive, unreleased `BiomeDefinition.colorDependsOnPosition(_:)` exposes the color resolver's
own spatial-dependency rule for fahlman/Chunksee#405 (Claude-F405-3). Clients can precompute static
colors without duplicating modifier rules. The resolver calls the same helper; color arithmetic
and cache interpretation are unchanged. Public-path tests cover every source and modifier,
including explicit grass overrides.
ClimateColorMap is shared with item grass tints. The narrow fixed-seed 2D swamp noise and slime
chunks share LegacyRandom's existing 48-bit generator rule; the slime predicate is unchanged.
All 28 registered blocks' 1,676 state/index cases, 30 compact-default cases, 8,864 biome colors
and 40,401 swamp positions match an independent official-26.3 probe. These tint APIs are unreleased
for #361; app adoption, biome selection/blending, rendering/cache identity and timing remain there.

`Tools/GameFacts/BlockStateValues` owns the release tool's property reduction for block tints,
fluid identity and upper-face support. Extractors supply their actual observations, including
explicit unknown answers, and retain their own provenance/output fields. The shared reverse-order
projection removes a property only when every remaining combination has one equal result.
This ownership change preserves generated data and interpretation identities; the helper is
included in the release entrypoint's compiler inputs and tool provenance.

`GameAssets.containsBlockDefinition(_:)` owns selected-jar blockstate-file evidence, excluding
GeneratedNonBlockDefinitions from BlockStateDefinitions.STATIC_DEFINITIONS after registered-block
precedence. No registered-block list is bundled. The shared validated resource path and ZIP directory
supply presence without decoding model payloads; a changed archive stays unknown. The existing
ZIP override-presence API treats that unknown as shadowing, so invalid higher resources never
expose lower ones. File presence is not proof of live/modded registry membership or drawable
resources. This additive #234 part-1 API needs a minor release; picture diagnostics remain part 2.
No region/chunk decoding, renderer or RegionFacts interpretation changes.

`GameAssets` owns read-only game-jar metadata, model inheritance and texture-resource access through
that same `ZipResources` owner. `Version.isStable` and `buildTime` read the optional `stable` and
ISO-8601 `build_time` fields independently from `version.json`; missing/malformed values do not
discard the jar or its other metadata. The client owns selection, using the newest installed
release and then the newest installed version of any kind if no release exists, as recorded on
fahlman/Chunksee#431. No name heuristic, content inventory or version gate is introduced. These
additive fields require a minor release and do not change RegionFacts interpretation.
`AssetModel` exposes generated item layers or cuboid elements,
resolved materials, tint indices, default/explicit UVs, rotations and GUI settings. It retains the
26.3 translucent-material and element-shading facts. The reader is immutable and Sendable; it has
no UI imports, image decoder, background-task owner or mutable cache. Parent/reference traversal,
JSON bytes and element counts are bounded; invalid/cyclic resources stay unavailable. Numeric
fields reject Boolean, nonfinite and nonintegral integer values rather than apply Gson coercions.
The official 26.3 JSON, CuboidModel/Element/Face deserializers, TextureSlots, ResolvedModel,
ItemModelGenerator, FaceBakery and ItemTransform establish the format/defaults. Synthetic tests
share the existing independent TestZIP writer; no game artwork is checked in. These additive APIs
are unreleased, tracked on #143. Chunksee chooses the installed jar, caches decoded images/colors, and owns
projection, compositing and display policy for fahlman/Chunksee#390 and #363.

The unreleased #156 change uses ZipBytes for both in-memory archives and file-backed game jars
or data packs. The existing directory/header parser is shared. Two temporary bounded byte windows
serve metadata validation and are discarded before the immutable reader is published; only copied
entry names/ranges and the source remain. Requested payloads are bounded to 32 MiB compressed and
16 MiB decoded, with the existing exact-size and CRC checks. File sources own one read-only
descriptor, use pread without a shared seek position, and keep that owner alive through each call.
The private file owner's stored Swift state is immutable and compiler-checked Sendable; no
unchecked annotation or shared mutable cache is used. Size and nanosecond modification/change
timestamps are checked around validation and resource reads. Changed archives do not permit
lower-priority fallback; replacing the path never mixes the old index/version with a new file.
The final reader closes the descriptor, including rejected initialization paths. Tests cover large
metadata boundaries, replacement, in-place edits/truncation, concurrent copies, malformed resources
and handle lifetime. Separate memory/latency measurement remains pending; no measured saving is claimed.

The #348 additive API makes `GameAssets.SourceIdentity` the single owner of the archive's
file-validity facts. Path discovery and the opened descriptor use the same regular-file check,
device/inode, size, mode, and nanosecond modification/change times. Clients compare the current
path identity with `GameAssets.sourceIdentity` and can query `isUnchanged` for the opened reader.
Data-backed readers have no file identity and are always unchanged. The Hashable identity includes
an opaque stable `cacheKey`; clients add the source URL and their interpretation inputs rather
than copying the metadata rule. It is a metadata identity, not a content hash or archive validation.
This preserves ZIP reads and interpretation versions; no save decoder or renderer changes. The
app removes its duplicated stat implementation after this API's minor release. Public-path tests
cover unchanged reuse, restoration with unchanged size/mtime, replacement, edits, and invalid files.

`GameAssets.defaultItemModel` resolves a caller-requested static fallback variant from item
definitions using that same model owner. `AssetItem` retains ordered model parts and typed tint
sources. Display-context selects use their explicit GUI case (string or list), otherwise the
fallback. Other select/range fallbacks, false condition branches and a range's lowest-threshold
entry when no fallback exists implement app #390's recorded default-variant choice; this API does not
evaluate live properties or saved model/trim overrides. Unsupported selected renderers/tints
return nil for the whole item; unselected model branches are ignored. GUI case tables reject
empty or duplicate match values, following the official 26.3 DisplayContext, SelectItemModel.SwitchCase
and SelectItemModelProperty.Type codecs. The reader also bounds these tables to 4,096 cases/values.
This corrects in-hand spear/spyglass choices and makes the flat trident illustration available
(Claude-F148-1). JSON, element, node and part
budgets span all selected models. RGB conversion is shared with ItemStack's saved-color reader;
grass tint sources expose the official 256×256 colormap sample without decoding an image.
JSON numeric fields use the shared game-number conversion and retain their semantic checks. These additive APIs are
unreleased, tracked on #147. The app selects this static representation, applies saved colors,
and owns images and caching. Potion color calculation uses ItemStack.potionColor. Saved firework
colors, blockstate selection and resource-pack layering remain separate; no UI or world writing
is added here.

The unreleased #234 diagnostics add typed-throwing model, default/saved item, block, plain-texture
and palette-recipe reads. Existing optional APIs delegate to those same paths. AssetReadError
reports missingModel/missingTexture only after the unchanged ZIP directory confirms absence;
successful reads keep their existing I/O path. Changed/unreadable entries, malformed definitions,
unsupported selected features/transforms, incomplete saved state, limits and unresolved helper
failures remain distinct. Model success does not establish texture availability or PNG validity.
The atlas reader retains source order and treats plain-sprite aliases as unsupported context;
later supported palette recipes can replace them. Missing atlas context never becomes a missing
model/texture verdict. Tests cover public readers, inherited failures, selected versus unselected
branches, saved selections, heads, CRC/source changes, aliases and resource limits. This additive
API needs a minor release and app adoption on fahlman/Chunksee#430; no save/region/cache
interpretation or renderer traversal changes.

The unreleased #236 `GameAssets.spawnEggItemID(for:)` query exposes the game's entity-to-egg
relationship when the jar's item definition is readable. Tools/GameFacts invokes the official
SpawnEggItem.byId after item components are bound; its ENTITY_DATA/TypedEntityData lookup is
code-only. Each generated entry names that source. No suffix heuristic, exception list or
version gate is used; unfamiliar relationships and missing resources return nil. Existing
item/model/texture readers own the picture. Custom prototype relationships cannot be inferred
from picture definitions. The additive API requires a minor release; fahlman/Chunksee#433 owns
app adoption and the symbol fallback. No saved-field, RegionFacts or dependency change.

The additive #286 `GameAssets.blockItemID(for:)` query returns a block's inventory item when
the selected jar supplies its readable item definition. The same Tools/GameFacts entrypoint
calls Block.asItem and checks Item.byBlock after registry bootstrap, including wall/standing
registrations; it omits the game's no-item AIR result. A nil result means no item or unavailable
code/resource facts, never a block-existence verdict. Saved state properties do not alter this
lookup. Clients read the actual saved block through the existing Dimension/Chunk API instead of
guessing from POI or block-entity categories. Item models and textures remain runtime data.
No name conversion, version gate, save/region/cache interpretation or dependency change is added.
This needs a minor release before app #433 adopts it.

`SpecialItemModel` supplies closed single-chest, shulker, shield, banner, conduit, decorated-pot,
copper-statue, mob-head and player-head cuboids for selected special item definitions, independently
of version labels. `Tools/GameFacts` generates their baked polygons, UVs, skin dimensions and
static poses from the game's actual layer builders and setupAnim methods. Skull kinds, statue
poses and default head skins come from the game's owners. `SpecialItemGeometry` converts these
facts through the common transform owner, retaining runtime material and saved-pattern selection.
The extractor verifies every emitted posed vertex and UV layout against the original polygons;
unsupported future geometry fails generation for inspection. No shapes or skin inventories are
maintained by hand. The texture ID and base GUI presentation still come from the jar. Texture mapping
shares SpriteMapper's namespace-preserving `entity/chest/` or `entity/shulker/` path prefix;
there is no list of accepted texture names. Waxed variants share their definition's texture.
Static selection uses the normal chest fallback, without evaluating Christmas dates. Missing
images remain a client fallback, as for ordinary models. The plain shield uses ShieldSpecialRenderer's
`entity/shield/shield_base_nopattern` skin; saved patterns/base colors remain separate from this
static default-variant API. Nonzero container openness and double chests
return nil. `AssetItemTransform` composes selected ancestor and local transforms in parent-to-child
order, matching Transformation.compose. The supported subset has positive X scale, same-sign
nonzero Y/Z scales, translation, identity/axis-aligned-half-turn left rotation and identity right rotation.
This subset handles the shulker's local quaternion turn and the shield's parent Y/Z sign flip.
Both come from their item definitions, not their GUI bases. Unsupported special transforms
remain unavailable rather than being dropped. Final special-model coordinates stay
within the existing -16...32 model range, and special parts share the item/model budgets.
No public enum case, image decoder, cache, artwork or world interpretation change is introduced.
Containers shipped for fahlman/Chunksee#395; the shield extension shipped in v0.55.0 for
fahlman/Chunksee#390. App adoption follows its own checks.

The v0.66.3 conduit extension shares that geometry/UV owner. ConduitSpecialRenderer
bakes the closed shell and uses `entity/conduit/base`; ConduitRenderer.createShellLayer defines
its 6×6×6 cube and 32×16 skin. The shared UV conversion now uses the skin's width and height;
existing 64×64 skins retain their mapping. The supplied item definition owns transforms and
base GUI presentation. The special renderer is stateless; active world-conduit animation stays
outside this item path. Existing part and coordinate limits still apply. No public API,
image decoder, app renderer, world interpretation or artwork is added. App adoption remains on
fahlman/Chunksee#390 after release.

The v0.67.0 decorated-pot extension shares that geometry and pattern-resource owner.
`ItemStack.potDecorations` retains four named side templates and their default/removed/named/inline
pattern facts; older lists and BlockEntityTag.sherds use the official back/left/right/front order
and missing-entry brick migration. Malformed present data stays unavailable, bounded to four
sides and 16 MiB of identifier strings. Template count and tooltip data do not select pictures.
ItemModelSelection includes these computed facts without changing ItemStack Codable or scan facts.
The generated renderer reuses the common part/UV mapping for the two deformed neck/rim cubes,
top/bottom planes and four outward side planes. A part pose composes through AssetItemTransform;
deformation moves vertices without stretching the nominal UV layout. The 23 sherd component
defaults come from the official Items registrations, with pattern assets resolved from the
supplied jar's decorated_pot_pattern data through the same path/JSON/budget owner as banner
patterns. Known vanilla non-pattern items and removed overrides stay blank; unknown mod defaults
remain unavailable. Geometry, material paths and all defaults are checked against official baked
models/registrations. No renderer, mutable cache, image decoder, artwork or world write is added.
App adoption and native pictures remain on fahlman/Chunksee#390 after release.

The v0.67.1 copper-golem-statue extension uses those same cuboids, deformations, face UVs
and element rotations. The selected definition supplies the required standing/sitting/running/star
pose and full texture resource. It preserves the namespace while normalizing `textures/*.png` to
the shared material format; other resource layouts stay unavailable. CopperGolemModel's four
static layers and CopperGolemStatueModel's root half-turn supply the generated geometry.
Nested forearm offsets/rotations compose before entering the existing element representation.
All eight vanilla definitions, four poses, four supplied image hashes and baked corner/UV pairs
are checked against the official jar. Block-state selectors use saved properties when available and the definition's fallback
otherwise; this does not simulate a live golem.
There is no new public API, artwork, image decoder, app renderer, cache or world write. Published
app adoption/native pictures remain separate on fahlman/Chunksee#390.

The unreleased #205 mob-head extension resolves the six static `minecraft:head` kinds through
that same geometry/material owner. Verified SkullModel, DragonHeadModel and PiglinHeadModel
layers supply their phase-zero cuboids, inflations, scales and rotations; skin IDs come from
SkullBlockRenderer's mapping. Explicit overrides preserve their namespace and use the renderer's
`textures/entity/` path. Mirrored cuboids keep their bounds, swap east/west face materials and
reverse U before the existing face rotation and item transform. This single shared rule handles
the dragon's mirrored horns/nostrils, while the common part pose handles its scaled head and jaw.
The public reader's baked corner/UV pairs, six texture hashes and supplied GUI transforms are
checked against the official 26.3/5023 jar. Absent/zero animation is supported; nonzero animation,
unknown kinds remain unavailable. No public API change,
player-skin download, image decoder, cache, app renderer, artwork or world write is added.
Published app adoption/native pictures remain on fahlman/Chunksee#390.

The unreleased #209 player-head extension adds `ItemStack.headSkin` and the matching
`ItemModelSelection.headSkin` identity. Current profile.texture supplies a local resource;
missing/removed profiles use the verified unprofiled default and other profiles remain unresolved.
Current components/removal take precedence over legacy SkullOwner. Only relevant picture fields
are read, not the complete account codec; malformed relevant fields stay unavailable, with a
16 MiB retained-identifier bound. ResolvableProfile/PlayerSkin.Patch and ClientAsset.ResourceTexture
establish the flat component shape and texture path; DefaultPlayerSkin supplies slim Steve.
The separate player-head renderer shares SkullModel's humanoid boxes with zombie heads,
the existing geometry/UV/transform/budget owner, and the verified translucent material. No guessed
UUID skin, online request, downloaded-skin-cache access, app renderer or world write is added.
This additive API requires a minor release and separate app adoption on fahlman/Chunksee#390;
unresolved online skins keep that broader issue open.

The unreleased #207 additive `AssetModel.Material.staticTextureAspectRatio` records verified
whole-skin width/height ratios. The special cuboid owner derives it from the same per-part skin
layout as its UV conversion and copies the existing texture, translucency and overlay recipe.
Conduit and skeleton/wither/creeper skins are 2:1; current other static skins are square. It does
not prescribe pixel resolution. Ordinary generated/element textures retain nil because this
reader has not established their frame layout. Clients can distinguish those ordinary textures
from known rectangular static skins without importing game-type rules. Public tests cover every
supported special family, ordinary absence and transformed pattern recipes; official PNG headers
verify the ratios. No image decode, cache, artwork or world write is added. App adoption is in
fahlman/Chunksee#421; the combined release including #206 needs a minor version bump.

Ordinary element models preserve translations and unit axis-aligned half-turns through that same
`AssetItemTransform` owner. Translation is in blocks and moves corners and rotation origins in
resolved 16-unit model space. Half-turns remap face direction, UV orientation, culling and shade
direction, and conjugate existing element rotations; rescaling, tints and GUI presentation stay
intact. Face orientation is shared with special cuboids. This places the colored beds' feet after
their heads and supports the straw bed's Y half-turn, without an item-ID exception. Transforms may
place a model outside its source JSON's corner bounds, but nonfinite results are rejected. Other
ordinary scales/rotations and transforms on generated layers remain unsupported. Selected-node
composition and whole-item budgets are unchanged. Translation shipped in v0.55.1; the half-turn
extension shipped in v0.57.1 for fahlman/Chunksee#390 with no public API or app drawing-path change.

`GameAssets.blockModel(for:)` matches supplied BlockState properties and resolves explicit
variants or every selected multipart piece through the existing model reader. Its `AssetBlock`
retains weighted alternatives, model IDs, X/Y/Z quarter turns and UV locking; it does not pick a
random model or project faces. `BlockProperties` supplies omitted values from
`GeneratedBlockDefaults`, extracted from each registered block's actual defaultBlockState by
Tools/GameFacts. Identical property dictionaries are shared; empty defaults need no entry.
Each group names its code source, and raw facts retain the concrete block class. Exact registered
identities are used for any parseable asset version. Explicit values win; unknown namespaces,
names or properties have no inferred defaults. Property-independent resource choices need none. Saved BlockState values remain unchanged. Predicates, model seed offsets
and color-driving properties share this owner. Missing properties remain unknown unless another
predicate term settles the result. Per-term multipart negation follows the selected resource's
format independently of version labels. Property domains are not registry-validated.
The Variant/Quadrant, BlockStateModelDispatcher and multipart codecs establish the format.
Strict JSON primitives share `AssetJSON` with item definitions; archive reads, parent resolution,
textures and the cumulative JSON/element budget retain their existing owners. Block selection
is additionally bounded to 256 selected models, 4,096 selectors/condition nodes or terms and
64 condition levels. The model reader shipped in v0.51.0; the compact-default correction is
unreleased on #195 for fahlman/Chunksee#363. BlockState.CODEC, StateHolder and StateDefinition
were verified against all 1,286 registered default states and 2,313 partial-property decodes in
the official 26.3 client. Public-path tests need no game data. App drawing, caches and performance
checks remain separate. No world, serialized model or RegionFacts version change.

`AssetBlock.selectedAlternatives(at:)` uses code-only seed methods regenerated by Tools/GameFacts
for every version label. The reader retains the multipart distinction, total weights and compact
seed offset, so position selection rereads no resources. Picture selectors cannot establish a
block's code behavior: a resource override can omit a bed's part selectors without changing its
seed method. GeneratedBlockModelSeeds records actual method formats and offsets, with provenance,
without becoming an existence or picture-availability catalog. The extractor checks all registered
states against BlockState.getSeed, including Int32-boundary positions, and retains public-path
weighted-choice vectors from LegacyRandomSource. Unknown methods keep overview alternatives and
can still select deterministic pictures; weighted choices remain unavailable. Shared BlockProperties
supplies saved values and actual generated defaults. Coordinates are checked before intentional
Int32 offsets and Int64 mixing. LegacyRandom retains weighted draws and per-part reseeding.
No serialized facts change. App drawing and cache adoption remain separate work after release.

`GameAssets.palettedTexture(_:in:)` interprets one readable atlas's generated palette sprites
through the existing bounded archive reader. `AssetPalettedTexture` carries the original base,
key-palette and replacement-palette texture IDs; palette resources use the `palettes/` prefix
when present, otherwise an existing older direct texture path is used.
Paletted, directory and single sources retain their declared precedence, including missing base
images and later plain overrides. Unsupported source kinds stay unavailable; version labels do not gate lookup.
Work is bounded to 16 MiB JSON, 256 sources and 4,096 generated sprite entries. No trim/material
catalog, resource-pack layering, image decoding or mutable cache is added.
`AssetPaletteMapping` owns the verified 26.3 replacement rule over unpremultiplied ARGB pixels:
RGB matching, transparent-key skipping, last duplicate winning and integer-multiplied alpha.
Palette arrays must have equal lengths and at most 4,096 entries. The official PalettedPermutations,
Palette/PaletteMapping, DirectoryLister, SingleFile and SpriteSourceList establish paths, ordering
and pixel semantics. Synthetic tests use the shared TestZIP writer without artwork. These APIs
are an unreleased foundation for fahlman/Chunksee#390; the app owns decoding/compositing/caching,
and saved trim selection remains separate.

`AssetModel.Face.textureCoordinates` owns the face's four normalized UV corners and quarter-turn
ordering. `AssetBlock.Alternative.textureCoordinates(for:facing:)` additionally applies UV lock
using the original face direction. BlockMath's face frames and FaceBakery's inverse transform
around the texture center are verified in 26.3. Exact quarter-turn arithmetic avoids trigonometric
roundoff; inverted/outside rectangles stay intact. Neither method changes model geometry, state
selection, weights, caches or sampling. These additive APIs are unreleased for fahlman/Chunksee#363;
the app's drawing-path adoption follows a reviewed release.

`BlockState.containsFluid(in:)` owns fluid-tag membership over code-generated BlockState.getFluidState
answers, with known-empty states independent of a missing runtime tag. The caller resolves the
world's composed fluid tag once; water membership is never bundled. `hasSolidUpperFace` separately
owns the isFaceSturdy(UP) support fact used by MapItem.getCorrectStateForFluidBlock, preserving
unknown results for rules that query world/block-entity context. Tools/GameFacts samples every
registered state and removes only proven irrelevant properties. Both facts share BlockProperties
for omitted defaults; explicit relevant saved values win. These additive queries do not change
existing scans, serialized facts, rendering or cache interpretation. App #443 adoption follows
release and owns its water-surface presentation and required paired renderer timing.

`BlockState.hasBlockEntityRenderer` exposes the generated client renderer registration for a
block, independently of its runtime model. Unknown code returns nil; it does not classify block
existence, saved entity presence or face coverage. The single generator cross-checks every state
through its actual EntityBlock factory (or the type factory when creation requires world context)
and dispatcher type lookup. This additive #232 item 1 API
changes no reader or cache interpretation; app #442 measures runtime geometry and textures.
