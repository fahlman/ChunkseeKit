# ChunkseeKit — Repository Instructions

Read with the shared `AGENTS.md`. Project record: fahlman/ChunkseeKit#1.

## Purpose

ChunkseeKit is the engine for reading Minecraft: Java Edition world saves. Ryan intends to
open-source it so others can build their own GUIs on it. The core library owns the file formats:
NBT, Anvil region files, chunk decoding, and the world-folder layout. The package's separate
ChunkseeIndex library owns aggregation over typed facts. Neither has UI or app code.
The Mac app **Chunksee** (`com.fahlsing.Chunksee`, fahlman/Chunksee) lives in its own
repository and depends on this package, the way Euchre depends on EuchreKit. Dependency direction:
**Chunksee app → ChunkseeKit**. Both were renamed from MCWorld and MCWorldKit on 2026-10-10
(fahlman/Chunksee#75).

- **Kind:** Swift package (a library plus a command-line tool). It is not a Mac app, so it has
  no `.xcodeproj`.
- **Products:**
  - `ChunkseeKit`, the library.
  - `ChunkseeIndex`, shared aggregation over the reader's typed facts. Its first API,
    `StoredItemTotal.totals(in:)`, owns per-ID quantities and outer-container counts, including
    nested contents. Available since v0.37.0.
  - `ChunkseeKitTestSupport`, synthetic save builders for test targets, using the reader's public
    NBT and compression APIs. Available since v0.35.0.
  - `chunksee`, a command-line tool that inspects a world and decodes every chunk (`scan`). It
    uses only the library's public API and serves as a working example for GUI authors.
- **License:** MIT (`LICENSE`).

**Key documents**

- [README.md](README.md): the public API, the format notes and what each release added.
- [Scripts/GameFacts](Scripts/GameFacts/README.md): the generator that extracts facts from the game's
  code. Read it before running or changing it.
- [Scripts/EntityTypes](Scripts/EntityTypes/README.md): the evidence for which records are mobs.
- [Docs/](Docs): the notes for each part of the library, listed under [Modules](#modules).

## Toolchain

Rechecked on 2026-12-16 against [Apple's App Store listing](https://apps.apple.com/us/app/xcode/id497799835?mt=12),
[its SDK table](https://developer.apple.com/xcode/system-requirements),
[Apple's release list](https://developer.apple.com/news/releases/) and the
[Swift releases](https://www.swift.org/install/macos/), then compared with the installed tools
and the project's settings. Xcode 27.3 (`27C47`) and macOS 27.3 (`26C62`) are the final
releases of 2026-12-14. Compiler and SDK versions below are from the selected final installation.

- **Compiler:** Xcode 27.3 (`27C47`) and Apple Swift 6.4.4 (`swiftlang-6.4.4.3.6`). The
  package requires `swift-tools-version: 6.4`.
- **Swift language mode:** 6, set explicitly with `swiftLanguageModes: [.v6]`.
- **SDK:** macOS 27.3 SDK (`26C57`). The package doesn't pin an SDK version.
- **Minimum macOS:** 27.3, set with `platforms: [.macOS("27.3")]` because PackageDescription
  names only whole versions. The package is Mac only. ChunkseeKit 0.94.0 and earlier tags keep
  the macOS 27 minimum; the Chunksee app raises its own minimum to 27.3 before it adopts a
  release that requires it.

## Commands

Run from the repository root:

```sh
swift build
swift test
```

To build the command-line tool:

```sh
swift build -c release
```

Then run it on a world folder. It only reads:

```sh
.build/release/chunksee "<world>"
```

The README's [Command-line tool](README.md#command-line-tool) section lists its other options.

To regenerate the facts extracted from the game's code, follow
[Scripts/GameFacts](Scripts/GameFacts/README.md).

## Checks

- **Required checks:** `swift build` then `swift test`, the first two commands under
  [Commands](#commands). The tests need no Minecraft data. Checks are proportional to the change: run the
  smallest check that would catch a mistake in it.
  - **Documentation-only changes** touch only Markdown files, such as `README.md` or this file,
    and no Swift, package, tool or test file. Publishing or merging one needs no build or test.
    Check its facts, commands and links, and run `git diff --check`, instead. This never covers
    a tag.
  - **Every other change**, including build settings such as the minimum macOS, runs the
    required checks once, in a clean checkout of the commit being published, and both must pass.
    ChunkseeKit has no windows or UI tests, so the full `swift test` is already the fast check,
    and there is no smaller subset. `swift build -c release` and `swift test -c release` are not
    required checks. The PR says which checks ran and why they were enough. The reviewer may ask
    for more.
  - **Reader source changes** touch `Package.swift` or any file that isn't hidden under
    `Sources/ChunkseeKit` or `Sources/CZlib`, generated files included. Each one, even in
    `Package.swift` alone, needs an independent review of two stored results, `regionFacts` and
    `blockCounts`, with a reviewed source fingerprint for each. Decide separately for each whether
    its meaning changed, and keep the earlier fingerprints. Before such a change, read
    `InterpretationSourceTests` in [World files](Docs/world-files.md) and in
    [Index library](Docs/index-library.md), whichever part you are changing.
  - **Changes under `Scripts/`** also run `swift test --package-path Scripts`. Like the required
    checks, it needs no Minecraft files and no Java.
  - **Changes to the fact generator, or to what it reads or writes,** also run the generator, as
    [its README](Scripts/GameFacts/README.md) describes: once to write its files, then with `--check`
    in a clean checkout of the commit that has them. This is the one check that isn't ordinary. It reads
    the installed Minecraft release and runs its code with Java, so it needs every tool under
    [Tools](#tools).
  - **Tags:** every tag candidate runs the required checks on its exact commit, even when the
    merges since the last tag were documentation-only, because a release ships everything since
    that tag. Passing them doesn't replace Ryan's release approval (see Releases).
  - **Reusing results:** a passing result counts again only under the shared rules' section 4:
    the same commit, toolchain, settings and dependencies. The same commit built with another
    Xcode or other settings needs a new run.
  - **Timing:** where this file or its notes ask for paired copied-world timing (reader, decoder and
    renderer-facing hot paths), that timing is still required, on the shipping release builds
    with the agreed inputs and procedure. One valid batch covers the change. If the hot path or
    the comparison changes after that batch, reassess it under the shared measurement and
    approval rules before relying on it. A change that touches none of those paths needs no
    timing.
  - **Which runs need an untouched Mac:** paired copied-world timing and any other measurement
    need a booked hands-off slot, with the Mac awake, on AC power and nobody using it. The
    required checks don't, because they open no windows and read no Minecraft data. They still
    go through the shared-Mac booking for the time they use.
- **Automated GitHub checks:** none exist. Ryan's projects run no hosted macOS CI, so the
  required checks run locally.

## Modules

| Module | Owns | May depend on |
|---|---|---|
| `CZlib` | Module map for the system `libz` | — |
| `ChunkseeKit` | `NBT` (read/write, modified UTF-8), `Compression` (zlib/gzip, bounded raw deflate, LZ4 block streams), `RegionFile`, `Chunk`/`ChunkSection`/`PalettedContainer`/`BlockState`, `World`/`Dimension`/`LevelInfo`, `BiomeSampler` | Foundation, CryptoKit, `CZlib` |
| `ChunkseeIndex` | World catalog and dimension-labelled enumeration, compact retained region inputs and dimension reconciliation/aggregation; matching-item and storage totals, connected biome areas, point-region lookup, grouped deposits, creature membership/identity and query interpretation/matching. No display names, localization, UI state or file decoding | Foundation, `ChunkseeKit` |
| `chunksee` | Command-line presentation only | `ChunkseeKit`, `ChunkseeIndex` |
| `ChunkseeKitTestSupport` | Shared synthetic section, chunk, region, UUID and file builders (`Fixtures.swift`), plus independent synthetic ZIP framing (`TestZIP.swift`) | Foundation, `ChunkseeKit`, `CZlib` |
| `ChunkseeKitTests` | Tests built with the public fixture builders; `CLIFixtures.swift` locates and launches the CLI built beside the test bundle | `ChunkseeKit`, `ChunkseeKitTestSupport`, `CZlib` |
| `ChunkseeIndexTests` | Public aggregation behavior over synthetic typed inputs and shared save fixtures | Foundation, `ChunkseeIndex`, `ChunkseeKit`, `ChunkseeKitTestSupport` |

- **Dependencies:** Foundation, Apple's CryptoKit and system zlib through `CZlib`. There are no package
  dependencies, so there is no `Package.resolved` to track (it is git-ignored).

The release tools are a package of their own, `Scripts/Package.swift`, with no package dependencies either.
Neither package depends on the other: nothing that uses the library builds the tools, and a damaged
generated file can't stop the tool that would replace it from building.

| Module in `Scripts/` | Owns | May depend on |
|---|---|---|
| `ToolSupport` | What the tools share: JSON, the folder that keeps one run's evidence, an installed release checked against its download, questions to the running game and its replies, and how a failure is reported | Foundation, CryptoKit |
| `GameFacts` | The generated files, from what the extractors read in the game, and the list of the generator's own files | Foundation, `ToolSupport` |
| `regenerate-game-facts` | The generator's command | Foundation, `GameFacts`, `ToolSupport` |
| `collect-entity-types` | The command that collects the evidence for which records are mobs | Foundation, `ToolSupport` |
| `conversation-stand-in` | Plays the program that asks Minecraft, for tests without Java | Foundation, `ToolSupport` |
| `GameFactsTests` | Tests of `GameFacts` and `ToolSupport`, from made-up facts, files and replies | Foundation, `GameFacts`, `ToolSupport`, `conversation-stand-in` |

The notes for each part say which type owns which rule, where the game's code shows it, and what
each change did to stored results. Read the one for the part you are changing or reviewing. What it
says is still a rule.

| Notes | Read before changing |
|---|---|
| [Index library](Docs/index-library.md) | `ChunkseeIndex`: world catalogs, block counts, deposits, totals and searches |
| [World files](Docs/world-files.md) | Regions, chunks, positions, scans, NBT and world-level saved data |
| [Dimensions, biomes, light and time](Docs/dimensions-and-light.md) | Dimension settings, data packs, biome definitions, sky light, clocks and natural spawns |
| [Block and item pictures](Docs/block-and-item-pictures.md) | The game jar's models, textures, tints and fluids |
| [Creatures, players and items](Docs/creatures-players-and-items.md) | Mobs, players, villagers, saved items, maps and statistics |
| [Format sources](Docs/format-sources.md) | Older-save upgrades, languages, text, JSON numbers and the release generator |

## Tools

| Tool | Where it is | If it goes missing |
|---|---|---|
| Swift, `swiftc` and Git | In Xcode, at `/Applications/Xcode.app`. `/usr/bin` runs the ones from the selected Xcode | Install Xcode from the Mac App Store, then select it with `sudo xcode-select -s /Applications/Xcode.app` |
| Minecraft's jars, to run the tools in `Scripts/` | `versions/<release>/` in `~/Library/Application Support/minecraft` | Install and start that release once in the Minecraft Launcher |
| Java, to run the tools in `Scripts/` | `runtime/` in the same folder. Use the one the release's own `.json` names | The launcher downloads it with the release |
| `unzip`, to run the tools in `Scripts/` | `/usr/bin/unzip`, a part of macOS | Reinstall macOS from macOS Recovery. That keeps the files on the Mac |

Building and testing need only Xcode, in both packages. The other three are for running the tools, which
includes the generator's `--check`.

## Releases

Ryan approved this process on 2026-10-09.

- A release is an annotated semantic-version tag on a commit that has been reviewed and merged
  to `main`:

  ```sh
  git tag -a vX.Y.Z -m '<summary>'
  git push origin vX.Y.Z
  ```

- Every tag needs Ryan's approval. Approval to merge is not approval to release.
- Before 1.0, the version number shows what changed:
  - Additive public API is a minor bump.
  - A breaking change is also a minor bump, but it must be named in the tag message. A breaking
    change includes adding a public enum case, because that breaks a downstream exhaustive
    `switch`.
  - Fixes that don't change the public API are a patch bump.
- Before tagging, run the required checks (`swift build` and `swift test`) on the exact commit
  being tagged, even after documentation-only merges. See "Required checks" above.
- Record the tag, its commit and the checks in the release's issue.
- The README and the notes in `Docs/` describe the code beside them. Don't mark anything there as
  unreleased, because nobody updates the mark when a tag is made. The tags, pull requests and issues
  say what was released when.
- Release order: tag ChunkseeKit first, then bump the Chunksee app's pin.
- The first release is `v0.1.0`, made after fahlman/ChunkseeKit#2 merges.
- **What can publish:** only pushing a version tag, because Swift packages are fetched by tag. No
  automatic job publishes one, and there are no GitHub releases.
- **No switch:** nothing technical stops anyone who can push from creating a tag, and a pushed tag
  is permanent (see [Repository protection](#repository-protection)). Only Ryan's approval comes
  before the push, so check it, and that no hold covers the release, right before pushing.

## Project rules

### Read, interpret, display

Ryan's rules, approved 2026-10-25:

- The code knows formats, not content. What exists (blocks, items, mobs, biomes, structures,
  versions) comes at runtime from the save, the installed Minecraft, the world's data packs
  and the language files.
- **WWMD — What Would Minecraft Do?** Do what Minecraft does, unless Ryan explicitly
  chooses otherwise.
- **Lists are for exceptions,** and exceptions are facts in the game's code that the data
  doesn't tell us. Each entry names its code source. Anything the data could supply is a defect.
- Code-only facts are regenerated by a tool at each release. They are never hand-typed and
  never kept per snapshot.
- **Show what we can.** Never hide saved data because it's unfamiliar. "Unknown" is only for
  the facts the data can't tell us.
- **No version numbers in code or UI text.** Data readers read any version whose files parse.
- **Be useful, not a pain.** Notices inform and never block.
- **No self-made maintenance.** A new Minecraft version should need no code change, or at
  most one tool run.

Ryan's storage rule, approved 2026-11-15 (fahlman/Chunksee#581): the app and Kit write
property lists for their own persistence and cache identities, never JSON. Existing JSON stores
start fresh; do not add conversions. External Minecraft and service JSON remains readable.
AssetJSON's transient decoder normalization and legacyTextData's reproduction of Minecraft's
historical sign/book spelling belong to that external-input exception, not storage or keys.
Agent check scripts and evidence are outside this product rule.

ChunkseeKit owns reading and interpreting game data; ChunkseeIndex aggregates its typed
facts. Clients choose presentation, including language and deliberate fallback colors or
symbols. Establish format behavior from the game's own definitions and code.

The notes under [Modules](#modules) describe the current code and its evidence; they are not
exceptions to these rules. No reader is limited to one game version. Generated defaults apply to
every saved version, and a missing default must not suppress other readable facts. Generated save
renames do follow the record's own data version, as the game's upgrade does.

Every game fact here is one of three kinds
([fahlman/ChunkseeKit#222](https://github.com/fahlman/ChunkseeKit/issues/222)):

- **Read** from the game's own files: the selected jar, the world's data packs, or the launcher's
  assets. Names, tags, biomes, dimensions, enchantments, models and trades are read this way.
- **Extracted** from the game's code by `Scripts/GameFacts`, for facts the game doesn't ship as data.
  Kit may still compute from them: it mixes a potion's tint from extracted effect colors.
  [fahlman/ChunkseeKit#227](https://github.com/fahlman/ChunkseeKit/issues/227) records why default
  block properties come from the generator and not from item models.
- **Design**: a deliberate choice that isn't a game fact, such as the separate search groups in
  `NotableBlock`.

Some code-only facts are still typed by hand. They are gaps in the rule above, not exceptions to it,
and moving them to the generator is tracked on #222. All but the last row are the ones the
[December 21, 2026 audit](https://github.com/fahlman/ChunkseeKit/issues/222#issuecomment-7930171090)
compared with Minecraft 26.4's code. All of them matched, and so does the last. Check every row at
each game release until the generator supplies it.

| Fact | Owner |
|---|---|
| Item durability | `VanillaItemDurability` |
| The pattern each pottery sherd gives a pot | `AssetPatternMaterial` |
| Pets that sit on command, and the collar an owned pet has when none is saved | `CreatureData` |
| Equipment slot order and slot groups | `EntityEquipment` |
| Hotbar, storage and ender-chest slots | `PlayerInventorySection` |
| Build-height limits | `DimensionType.validYBounds` |
| Horizontal limit for light checks | `MonsterSpawnLight` |
| Range an enchantment definition's `max_level` may have. Levels saved on items aren't limited by it | `EnchantmentDefinition` |
| Attachment of a banner model that names none | `SpecialItemModel` |
| World border center and movement time when a save leaves them out. The generator only checks that both are 0 | `World.worldBorder(of:)` |

Game algorithms, such as random numbers, swamp grass noise, biome cells and slime chunks, are
rewritten in Swift from the game's code. The jar has no data for them.

### Ryan's worlds

Ryan set these rules on 2026-12-13.

- **Real worlds:** Ryan's real worlds are in
  `~/Library/Application Support/minecraft/vanilla/release/saves/`. Agents may read them; never
  edit one without Ryan's permission, and use copies for anything that could write to one or
  open it in Minecraft.
- **Backups:** world backups go in
  `~/Library/Application Support/minecraft/vanilla/release/backups/`, named as Minecraft names
  its own: `YYYY-MM-DD_HH-MM-SS_<World name>.zip`, holding the `<World name>/` folder. Never
  overwrite a backup.

### Repository protection

The repository is public. GitHub provides secret scanning with
push protection, Dependabot alerts and security updates, and private vulnerability reporting.
It requires approval for `pull_request` workflow runs from all external contributors' forks.
Two active rulesets have no bypass: "Protect main branch" stops the default branch from
being deleted or force-pushed, and "Protect release tags" stops any tag from being deleted,
moved or force-pushed. Since 2026-12-10 the tag ruleset covers every tag, not only `v*`. A
pushed tag is therefore permanent. Neither ruleset requires pull requests or status checks;
review and merging follow the shared rules.
