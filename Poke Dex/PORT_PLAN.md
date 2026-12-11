# Poke Dex Port Plan

Port of the Windows app `PokeDex.exe` (v1.2 Build 34, 2017-11-16) to a native **macOS** app in the Xcode project at `Xcode/`, built on the shared `Packages/DexKit` (`DexAppKit`) package. Paths in this plan are relative to this folder (`Poke Dex/` in the repo).

- **Source:** `Windows/PokeDex.exe`, a 32-bit WinForms app on .NET (obfuscated with Dotfuscator) reading SQLite via `System.Data.SQLite`.
- **Target:** the app target in `Xcode/Poke Dex.xcodeproj`. Bundle ID `com.github.arkadeleon.Poke-Dex`. Swift 6 concurrency-ready with standard `nonisolated` default isolation (matching `Packages/DexKit`). App Sandbox and Hardened Runtime.
- **Platform:** **macOS only, minimum macOS 26 Tahoe.** Never use an API newer than macOS 26, not even behind `if #available`.
- **UI:** AppKit, built in code on top of `DexAppKit`. Standard macOS controls, menus, windows, tabs, responder chain, sortable column tables, and state restoration.
- **Verification:** No unit test targets or test schemes. Every phase verifies with a clean `xcodebuild` and throwaway Swift 6 drivers against the exe's literal SQL and formulas (drivers never enter the repo).

---

## 1. Evidence summary (from static analysis of `Windows/`)

All facts below were extracted read-only via `python3 -I` (PE headers, .NET `BSJB` metadata, manifest resources, and Dotfuscator `#US` string decryption) without executing any original Windows binary.

| Fact | Evidence |
|---|---|
| Obfuscated .NET WinForms exe | `PokeDex.exe` (2,086,400 B, `MZ` PE). Dotfuscator-encrypted `#US` heap (UTF-16 byte-swap + `(salt + 2*i)` / `(salt + 2*i + 1)` XOR); 3,339 strings decoded |
| Disguised encrypted SQLite DB | `System.Data.SQLite.Linq.dll` (18,331,648 B, MD5 `87c812805faf1051c91dd5570663d7d0`, no `MZ` header). Connection string `Data Source=.\System.Data.SQLite.Linq.dll; Password=DontStealMyWork!` uses a decoy password; real RC4 password is constructed at runtime (to extract in G1) |
| Disguised .NET image assembly | `System.Data.SQLite.EF6.dll` (13,899,776 B, `MZ` PE) is actually assembly `Image_PokeDex_ImgFile`, containing **10 manifest resources (3,678 images)** |
| Embedded UI/icon resources | `PokeDex.exe` contains `PokeDex.Resource Image.resources` (109,943 B, **87 items**) plus 15 form resource tables `a.resources`…`o.resources` (`e.resources` has 0 keys) |
| 9 UI languages | `Windows/Language/Language.{de-DE,en-US,es-ES,fr-FR,it-IT,ja-JP,ko-KR,zh-CN,zh-TW}.resources`, **166 `Lang_*` keys** each |
| SQLite runtime DLLs | `SQLite.Interop.dll` (691,200 B) and `System.Data.SQLite.dll` (278,528 B) — standard SQLite runtime, not needed on macOS |
| 16 Learnset Game Versions | `Form_Main` menu `_Menu_GameID{1,4,5,7,8,10,12,13,15,16,18,20,22,24,26,28}` covering Gen 1 (R/G/B) through Gen 7 (US/UM) |
| 8 Online Wiki links | `52pokeCN`, `BulbapediaEN`, `PokeWikiJP`, `PokeWikiKR`, `PokeWikiDE`, `PokepediaFR`, `PoketecaES`, `PokeCentralIT` |

### 1.1 Tables referenced by the exe (55 identifiers)
```
Entity / relation tables (DB_*):
  DB_AB_Basic      DB_IT_Basic      DB_MV_Basic      DB_NO_NT         DB_NO_VS
  DB_NO_VS_I       DB_PM_AdvVSType  DB_PM_Basic      DB_PM_Evo        DB_PM_MV

Lookup / localized tables (ID_*):
  ID_AB_Des        ID_AB_EffectOn   ID_AB_Name       ID_AB_Target     ID_AB_Trigger
  ID_ID_Color      ID_ID_Flag       ID_ID_Game       ID_ID_Generation ID_ID_Pokedex
  ID_ID_Type       ID_IT_Des        ID_IT_Name       ID_LV_Name       ID_MV_Category
  ID_MV_Des        ID_MV_Name       ID_NO_Accuracy   ID_NO_BaseTameness ID_NO_Exp100
  ID_NO_HatchCycle ID_NO_PP         ID_NT_Name       ID_PM_Des22      ID_PM_Des23
  ID_PM_Des24      ID_PM_Des25      ID_PM_Des26      ID_PM_Des27      ID_PM_Des28
  ID_PM_Des29      ID_PM_EggGroup   ID_PM_EvoStage   ID_PM_EvoType    ID_PM_Forme
  ID_PM_GenderRatio ID_PM_Name      ID_PM_Species
```
Exact column names, row counts, and `_0`…`_8` language column mappings will be verified in G1 once the database is decrypted.

### 1.2 Image inventory (3,765 images total)
From `System.Data.SQLite.EF6.dll` (`Image_PokeDex_ImgFile`, 3,678 images):

| Resource | Count | Bytes | Sample keys | Usage |
|---|---:|---:|---|---|
| `PM_Big` | 1,051 | 8,651,686 | `PM_Big_0001`… | Pokémon detail artwork |
| `PM_Small` | 1,051 | 785,623 | `PM_Small_0001`… | Pokémon list/evolution/learnset icons |
| `IT_Big` | 501 | 2,574,176 | `IT_Big_001`… | Item detail artwork |
| `IT_Small` | 753 | 486,260 | `IT_Small_001`… | Item list icons |
| `Type` | 162 | 497,522 | `Type_01_0`…`8` | 18 types × 9 languages (localized bitmap text) |
| `PM_BSEV` | 126 | 388,000 | `PM_BS_ATK_0`… | Localized base stat / EV label bitmaps |
| `PM_Shape` | 14 | 11,055 | `PM_Shape_01`…`14` | Pokédex body shape silhouettes |
| `MV_Range` | 9 | 3,605 | `MV_Range_1`…`9` | Move targeting range diagrams |
| `IT_Bag` | 8 | 4,190 | `IT_Bag_1`…`8` | Item bag pocket icons |
| `MV_Category` | 3 | 1,857 | `MV_Category_1`…`3` | Physical / Special / Status icons |

From `PokeDex.exe` (`PokeDex.Resource Image.resources`, 87 images):
- 9 language flags (`Flag_*`), 27 Poké Balls (`PokeBall_01`…`27`), 45 localized status icons (`Stat_{Burn,Freeze,Paralyze,Poison,Sleep}_{0..8}`), plus `IT_TM_01`, `Yes_8x8`, `No_8x8`, `ZoomIn_8x8`, `ZoomOut_8x8`, and `blank16`.

### 1.3 Form → module map (14 named forms in `#US`)
| Internal form name | Button key | Role in exe | Port target |
|---|---|---|---|
| `Form_Main` (`a.resources`, 47 keys) | – | Launcher (13 buttons, 16 Game Version items, 9 Languages, 8 Wikis) | `DexMainWindowController` sidebar + `View ▸ Game Version` + `Help` wiki links |
| `Form_Dex_PM` | `DexPM` | Pokémon Dex (full list, filters, stats, learnsets, evolutions, matchups) | **Pokémon** (consolidated primary module) |
| `Form_Dex_PMS` | `DexPMS` | Pokémon Dex Classic (compact/classic layout) | **Merged into Pokémon** (extra columns toggleable) |
| `Form_Dex_MV` | `DexMV` | Moves Dex | **Moves** |
| `Form_Dex_AB` | `DexAB` | Abilities Dex | **Abilities** |
| `Form_Dex_IT` | `DexIT` | Items Dex | **Items** |
| `Form_Other_VSEffectiveness` | `OtherVSE` | Type Effectiveness chart (Normal & Inverse Battle) | **Type Effectiveness** (`.singlePane`) |
| `Form_Other_NTEffectiveness` | `OtherNTE` | Nature Effectiveness chart (25 natures, +10% / −10% stats & flavors) | **Nature Effectiveness** (`.singlePane`) |
| `Form_App_MoveEffectCalculator` | `AppMEC` | Move Effectiveness Calculator (multi-type / coverage analysis) | **Move Effectiveness** (`.singlePane`) |
| `Form_App_TargetSpeedCalculator` | `AppTSC` | Target Speed Calculator (IV/EV/Nature/Boost/Item/Ability speed tiers) | **Speed Calculator** (`.singlePane`) |
| `Form_App_IVCalculator` | `AppIVC` | IV Calculator (stats across levels → possible IV ranges) | **IV Calculator** (`.singlePane`) |
| `Form_App_CatchRateCalculator` | `AppCRC` | Catch Rate Calculator (ball, HP, status, catch rate → capture %) | **Catch Rate** (`.singlePane`) |
| `Form_App_BreadChainCalculator` | `AppBCC` | Breeding Chain Calculator (note exe typo `"Breading"`) | **Breeding Chain** (`.singlePane`) |
| *(No form found; `e.resources` empty)* | `AppDC` | Damage Calculator button exists on `Form_Main`, but **no `Form_App_DamageCalculator` exists in v1.2 Build 34** | **Omit stub** unless G2 IL check reveals hidden code (see §5) |
| `Form_Menu_About` (`f.resources`, 16 keys) | – | About / Credits (Pokemon.com, Project Pokemon, CC license) | Standard macOS About panel |

---

## 2. Target Architecture & `DexAppKit` Integration

### 2.1 Directory layout
```
Poke Dex/
  PORT_PLAN.md
  Windows/                    # Original files (read-only, never modified)
  Tools/
    decrypt_db.py             # Pure-Python RC4 DB decryptor (G1)
    dump_schema.py            # Generates Tools/schema.md (G1)
    extract_strings.py        # Windows/Language/*.resources -> Dex.xcstrings (G2)
    extract_images.py         # EF6.dll + exe resources -> xcassets (G2)
    extract_sql.py            # Decoded #US + IL -> Tools/sql/ (G2)
    schema.md                 # Generated DB schema & language column map
    sql/                      # Reference SQL & formula notes per form
  Xcode/
    Poke Dex.xcodeproj        # Links local package ../../Packages/DexKit (DexAppKit)
    Poke Dex/
      App/                    # PokeDexApp (@main), PokeDexConfiguration, PokeModule,
                              # PokeSettings (gameVersion), AboutPanel, WikiLinks
      Data/                   # GameVersion, PokeType (18 types + colors), Nature,
                              # shared lookup caches
      Features/
        Pokemon/              # Pokémon list, filters, detail (stats, evolutions,
                              # type matchups, learnsets, flavor text)
        Moves/                # Moves list, filters, detail (flags, learners)
        Abilities/            # Abilities list, detail (Pokémon with ability)
        Items/                # Items list, bag pocket filter, detail
        Charts/               # Type Effectiveness (Normal/Inverse), Nature chart
        Calculators/          # Move Effectiveness, Target Speed, IV, Catch Rate,
                              # Breeding Chain (pure nonisolated engines + AppKit UIs)
      Shared/                 # TypeBadgeView, BaseStatBarsView, RangeFilterView,
                              # MoveRangeDiagramView
      Resources/              # pokedex.sqlite, Dex.xcstrings, Localizable.xcstrings,
                              # GameImages.xcassets, ArtworkImages.xcassets, Assets.xcassets
```

### 2.2 Sidebar structure (`DexSidebarSection`)
12 active modules in 3 sections:

| Section | Modules | Layout |
|---|---|---|
| **Pokédex** | Pokémon, Moves, Abilities, Items | `.masterDetail` |
| **Reference** | Type Effectiveness, Nature Effectiveness | `.singlePane` |
| **Calculators** | Move Effectiveness, Speed Calculator, IV Calculator, Catch Rate, Breeding Chain | `.singlePane` |

*(If G2 reveals `AppDC` has implemented logic in `PokeDex.exe`, Damage Calculator joins Calculators as a 6th `.singlePane` module.)*

### 2.3 Key design decisions
1. **Standard `nonisolated` default isolation:** Matches `Packages/DexKit`. Data models, SQL row decoders, and calculator engines are naturally `nonisolated` and `Sendable`; AppKit view controllers, views, and `@Observable` UI state are explicitly `@MainActor`.
2. **Direct `DexAppKit` usage:** Use `DexSettings`, `DexNavigator`, `DexDestination`, `DexModuleController`, `DexColor`, and `DexModuleID` directly with a lightweight `PokeModule` enum.
3. **Native Retina badges and stat bars:** Render localized type pills (`TypeBadgeView`), base stat / EV bars (`BaseStatBarsView`), and status pills (`StatusBadgeView`) natively instead of shipping the exe's 333 localized text bitmaps (`Type_*`, `PM_BSEV`, `Stat_*`), preserving artwork and icon assets (`PM_Big`, `PM_Small`, `IT_Big`, `IT_Small`, `PM_Shape`, `IT_Bag`, `MV_Category`, `MV_Range`, `PokeBall_*`).
4. **Lazy learnset loading:** Query `DB_PM_MV` per selected Pokémon or Move and active `GameVersion`, cancelling in-flight tasks on selection change.
5. **Toolbar & filter controls:** Use `NSPopUpButton` for large selectors (16 Game Versions, 7 Generations, 18 Types, Egg Groups) and reserve `NSSegmentedControl` for small 2–4 option toggles. Add numeric range filtering (`RangeFilter`) for Base Stats and Move Power/Accuracy/PP.
6. **Incremental localization:** Add `Localizable.xcstrings` translations across all 9 languages in each phase, keeping `Dex.xcstrings` faithful to the extracted `.resources` files while fixing obvious exe typos (`"Breeding Chain"`, `"Alola"`, `"Usable Out of Battle"`) in app strings.

### 2.4 `DexAppKit` extensions in Phase 1
Small, backward-compatible additions to `Packages/DexKit/Sources/DexAppKit`:
1. **Explicit `Database` injection** alongside `Database.game`.
2. **Optional `reloadTrigger`** on `EntryListViewController` and `EntryDetailViewController` so `Poke Dex` reloads on `(gameLanguage, gameVersion)`.
3. **Reusable `RangeFilter`** (optional `min`/`max` integer bounds) alongside `FilterGroup` in the filter popover.
4. **Language column mapping** (only if G1 discovers `Poke Dex`'s `_0`…`_8` order differs from `GameLanguage`'s defaults).

### 2.5 Game Version menu & toolbar
- `PokeSettings` (`@MainActor @Observable`, persisted in `UserDefaults`) stores `gameVersion: GameVersion` (defaulting to Gen 7 Ultra Sun / Ultra Moon, ID 28, or matching the exe's default).
- Exposed in two places:
  1. `View ▸ Game Version` submenu via `DexMenuExtensions.viewMenuItems` (replacing `Form_Main`'s `_Menu_GameID*` menu).
  2. A compact `NSPopUpButton` `ToolbarAccessory` on modules affected by version (Pokémon, Moves, Breeding Chain), keeping full room for `NSSearchToolbarItem`.
- `Help` menu adds the 8 Online Wiki links (`52poke`, `Bulbapedia`, `PokeWiki`, etc.) via `DexMenuExtensions.helpMenuItems`.

---

## 3. Phased Plan

Each phase is sized at **1–2 days** and ends with a concrete **"Done when"** verification check.

### Groundwork

#### G1: Decrypt the database and inspect schema [1–2 d] ✅ done 2026-12-11
- **Findings:**
  - `Password=DontStealMyWork!` in the connection string is a decoy. The real RC4 password is assembled from three `int[]` `FieldRVA` arrays (`0x1a4000`, `0x1a4020`, `0x1a4038`): `Fxxk_0ff_u_A$$Hole!`.
  - Codec: System.Data.SQLite legacy RC4, reset per 1,024-byte page, keyed by the first 16 bytes of SHA-1(UTF-8 password).
- `Tools/decrypt_db.py`: pure Python, decrypts all 17,902 pages of `Windows/System.Data.SQLite.Linq.dll`; `VACUUM INTO` → `Xcode/Poke Dex/Resources/pokedex.sqlite` (18 MB, `PRAGMA integrity_check` = `ok`).
- `Tools/dump_schema.py` → `Tools/schema.md`:
  - **63 tables** (no indexes, views, or triggers): 1,051 Pokémon forms (`DB_PM_Basic`, 807 species in `ID_PM_Name`), 728 Moves (`DB_MV_Basic`), 234 Abilities (`DB_AB_Basic`), 959 Items (`DB_IT_Basic`), 1,051 Evolution rows (`DB_PM_Evo`), 2,304 ability-adjusted matchups (`DB_PM_AdvVSType`), 18×18 Normal/Inverse type matrices (`DB_NO_VS`, `DB_NO_VS_I`), 25 Natures (`DB_NO_NT`), and **16 separate per-version learnset tables** (`DB_PM_MV{1,4,5,7,8,10,12,13,15,16,18,20,22,24,26,28}`, 518,041 rows total).
  - **Language suffix order confirmed:** `_0`…`_8` = `en, zh-CN, zh-TW, ja, ko, de, fr, it, es` (matches `DexAppKit`'s `GameLanguage` directly). Only 3 Korean lookup columns are empty (`ID_AB_EffectOn`, `ID_AB_Target`, `ID_AB_Trigger` `_4`), falling back to English.
  - `DB_PM_Basic` height/weight columns store imperial (`_0`: inches, lbs) and metric (`_1`: meters, kg).
  - `ID_PM_Des22`…`29` hold Gen 6–7 Pokédex descriptions (`X`, `Y`, `OR`, `AS`, `S`, `M`, `US`, `UM`).
- **Done when:** ✅ `PRAGMA integrity_check` returns `ok`, all 63 tables are documented in `Tools/schema.md`, and the `_0`…`_8` language order is confirmed.

#### G2: Extract strings, images, SQL queries, and color palettes [1–2 d] ✅ done 2026-12-11
- `Tools/dotnet_resources.py`: copied from `MHXX Dex/Tools/` for standalone pure-Python PE/`.resources`/IL reading.
- `Tools/extract_strings.py` → `Xcode/Poke Dex/Resources/Dex.xcstrings`: **166 keys × 9 languages** (`Lang_Type` renamed to `TypeLabel`; no-break spaces normalized).
- `Tools/extract_images.py`:
  - `Xcode/Poke Dex/Resources/GameImages.xcassets`: **1,909 images (1.00 MB)** (`PM_Small` 1,051, `IT_Small` 753, `PokeBalls` 27, `GameVersions` 16, `PM_Shape` 14, `Modules` 13, `MV_Range` 9, `Flags` 9, `IT_Bag` 8, `Misc` 6, `MV_Category` 3).
  - `Xcode/Poke Dex/Resources/ArtworkImages.xcassets`: **1,552 images (10.92 MB)** (`PM_Big` 1,051, `IT_Big` 501).
  - Skipped the 333 localized text bitmaps (`Type_*`, `PM_BSEV`, `Stat_*`) in favor of native Retina views.
- `Tools/extract_sql.py` → `Tools/sql/`:
  - Statically decoded Dotfuscator string decryptor (`0x06000001`, seed `0x1F7DB302`, UTF-16 byte-swap + XOR) across all 30 TypeDefs and 466 MethodDefs.
  - Generated `Tools/sql/README.md`, 11 `.sql.txt` dumps covering all 5 Dex forms, all 5 calculators, and the central data-access class (`type_22`, 24 SQL methods; 39 SQL methods total), plus `Tools/sql/colors.md` sampling exact RGB hex values for all 18 types and 5 status conditions.
  - **Confirmed `_Button_AppDC` (Damage Calculator) is an unimplemented stub:** `TypeDef 4 (e)` is `PokeDex.Properties.Resources` (not a form), and `_Button_AppDC` only appears in `Form_Main`'s `InitializeComponent` and language updater with no backing form in v1.2 Build 34. Omitted from the sidebar as planned.
- **Done when:** ✅ `Dex.xcstrings`, both asset catalogs, `Tools/sql/` (39 SQL methods + `colors.md`), and the `AppDC` verification are complete.

### Group A: Foundation

#### Phase 1: `DexAppKit` extensions & Xcode project skeleton [1–2 d] ✅ done 2026-12-11
- Backward-compatible `DexAppKit` extensions in `Packages/DexKit/Sources/DexAppKit`:
  - `Database.open(resourceName:bundle:)` alongside `Database.game`.
  - `RangeFilter` (`@MainActor @Observable`, `nonisolated struct Snapshot`) + numeric `min – max` fields in `FilterViewController` and `ListState.rangeFilters` / `hasFilters`.
  - Explicit `database` injection and `reloadTrigger: (@MainActor () -> String)?` on `EntryListViewController` and `EntryDetailViewController`.
  - `DexMainWindowController` updated to use `state.hasFilters` and pass `rangeFilters`.
- Created `Xcode/Poke Dex.xcodeproj` (`project.xcproj` + shared `Poke Dex.xcscheme`, macOS 26 minimum, Bundle ID `com.github.arkadeleon.Poke-Dex`, App Sandbox, Hardened Runtime, Swift 6 mode, standard `nonisolated` default isolation, local SPM dependency on `../../Packages/DexKit` → `DexAppKit`, no test targets), `Assets.xcassets`, and 9-language `Localizable.xcstrings`.
- Implemented `GameVersion` (16 learnset tables), `PokeDatabase`, `PokeSettings` (`gameVersion`), `PokeModule` (11 modules in 3 sections), `WikiLinks` (8 Online Wikis), `AboutPanel`, `PokeDexConfiguration` (`View ▸ Game Version` submenu, `Help ▸ Online Wiki`, and General Settings row), and `PokeDexApp`.
- **Done when:** ✅ `DexKit` builds cleanly (`swift build`), `Poke Dex` passes Swift 6 strict concurrency + `MemberImportVisibility` typecheck with 0 errors/0 warnings, `MHXX Dex` passes full typecheck with 0 errors, and a throwaway Swift 6 driver verifies `pokedex.sqlite` across all 9 languages, all 16 learnset tables (518,041 rows), and `RangeFilter`/`ListState`.

#### Phase 2: Shared Pokémon UI components & lookup models [1 d] ✅ done 2026-12-11
- `Data/PokeType.swift`: 18 types (`1...18`) with official RGB colors from `Tools/sql/colors.md`, automatic contrast foreground colors, `ID_ID_Type` localized loader, and `TypeEffectiveness` / `BattleRule` (`DB_NO_VS` & `DB_NO_VS_I`) single/dual-type multiplier evaluator.
- `Data/GameVersion.swift`: added `databaseNames(in:language:)` loading `ID_ID_Game` (`1...29`) alongside the 16 learnset versions.
- `Data/StatusCondition.swift`: 5 status conditions (`Burn`, `Freeze`, `Paralyze`, `Poison`, `Sleep`) with 9-language `Localizable.xcstrings` entries and badge colors.
- `Shared/TypeBadgeView.swift`: native Retina `TypeBadgeView` + reusable `TypeBadgePairView` with VoiceOver labels.
- `Shared/BaseStatBarsView.swift`: `PokeStat`, `BaseStats`, and native horizontal `BaseStatBarsView` (HP–Spe + Total, tier color-coding, monospaced digits, VoiceOver summary).
- `Shared/StatusBadgeView.swift`: native Retina `StatusBadgeView` pill.
- **Done when:** ✅ Swift 6 + `MemberImportVisibility` typecheck passes with 0 errors/0 warnings; throwaway Swift 6 driver verifies `ID_ID_Type` (18 types × 9 languages), `DB_NO_VS` & `DB_NO_VS_I` (324 + 324 multipliers, 120 non-neutral each), `ID_ID_Game` (29 games / all 16 learnset IDs × 9 languages), and `BaseStats`.

### Group B: Core Pokédex Modules

#### Phase 3: Pokémon — list & filters [2 d] ✅ done 2026-12-11
- `Features/Pokemon/Pokemon.swift`: `PokemonFormeCategory` (`.single`, `.multi`, `.mega`, `.alola`) and `Pokemon` list model loading all 1,051 forms via `DB_PM_Basic` joined with `ID_PM_Name`, `ID_PM_Forme`, `ID_PM_Species`, `ID_ID_Type` (×2), `ID_AB_Name` (×3), `ID_PM_EggGroup` (×2), `ID_ID_Color`, `ID_PM_GenderRatio`, `DB_PM_Evo`, and `ID_PM_EvoStage` (`ORDER BY a.PM_ID_Dex1, a.PM_ID`).
- `Features/Pokemon/PokemonFilters.swift`: 7 `FilterGroup`s (Type, Generation 1–7, Forme, Egg Group, Color, Gender Ratio, Evolution Stage) + 7 Base Stat `RangeFilter`s (Total, HP, ATK, DEF, SPATK, SPDEF, SPD) + multi-field search (Name/Forme, Dex #, Species, Abilities).
- `Features/Pokemon/PokemonModuleController.swift`: sortable, hideable, autosaved `NSTableView` (`PokemonList`) with 10 visible columns (including `TypeBadgePairView` cells) + 6 hideable Classic columns (Abilities, Egg Groups, Generation, Species, Color, Gender Ratio), plus `GameVersion` toolbar `NSPopUpButton` accessory; wired into `PokeDexConfiguration` with temporary detail placeholder until Phase 4.
- **Done when:** ✅ Swift 6 + `MemberImportVisibility` typecheck passes with 0 errors/0 warnings; throwaway Swift 6 driver verifies all 1,051 Pokémon across all 9 languages, `BS_TTL` equality, and 76 filter/range/search checks against `Form_Dex_PM`'s literal SQL with 0 mismatches.

#### Phase 4: Pokémon — detail (stats, evolutions, matchups, flavor text) [2 d] ✅ done 2026-12-11
- `Features/Pokemon/PokemonDetail.swift`: full `Sendable` detail model & SQL loader (`DB_PM_Basic`, `DB_PM_AdvVSType`, `DB_PM_Evo` + `ID_PM_EvoType` with item/move/Pokémon condition resolution & cross-links, `ID_PM_Des22`…`29` with localized game names from `ID_ID_Game`, and Normal/Inverse type matchups).
- `Features/Pokemon/PokemonTypeMatchupsView.swift`: native defensive type matchup view with Normal/Inverse `NSSegmentedControl`, optional ability-modified matchup `NSPopUpButton` (shown when `DB_PM_AdvVSType` alters multipliers, e.g. Wonder Guard / Levitate / Thick Fat), and `4×` / `2×` / `½×` / `¼×` / `0×` wrapping `TypeBadgeView` rows.
- `Features/Pokemon/PokemonDetailViewController.swift`: `DetailStackView`-based detail pane with `PM_Big` artwork header + National # / Generation / `PM_Shape` silhouette + `TypeBadgePairView`, `BaseStatBarsView` + EV Yield, Profile & Training `StatsGridView` (with clickable Ability links to **Abilities**), Type Matchups, Evolution Chain `DetailTable` (linking to **Pokémon**, **Items**, and **Moves**), and Pokédex Descriptions highlighting the active `GameVersion`. Replaced placeholder in `PokemonModuleController`.
- **Done when:** ✅ Swift 6 + Approachable Concurrency (`NonisolatedNonsendingByDefault`, `InferIsolatedConformances`, `MemberImportVisibility`) typecheck passes with 0 errors/0 warnings; throwaway Swift 6 driver verifies all 1,051 Pokémon forms (stats, EVs, 18,918 Normal/Inverse matchups, 212 ability-modified matchups, 2,428 evolution edges, 5,414 descriptions) and 9-language loading with 0 mismatches.

#### Phase 5: Pokémon — learnsets (`DB_PM_MV`) [1–2 d] ✅ done 2026-12-11
- `Features/Pokemon/PokemonLearnset.swift`: `LearnMethodCategory` (`.all`, `.levelUp`, `.tmhm`, `.egg`, `.tutor`, `.other`) and `PokemonLearnsetEntry.load(pokemonID:version:in:language:)` lazily querying `DB_PM_MV<version>` joined with `ID_LV_Name`, `DB_MV_Basic`, `ID_MV_Name`, `ID_ID_Type`, and `ID_MV_Category`.
- `Data/PokeType.swift`: added `dexColor` and `dexForegroundColor` for `DetailTable` type cell styling.
- `Features/Pokemon/PokemonDetailViewController.swift`: added Learnset section with compact `NSSegmentedControl` category filter and sortable `DetailTable` (`PokemonDetailLearnset`: Method, Move link to **Moves**, Type pill styling, Category icon, Power, Accuracy, PP); switching `GameVersion` cancels in-flight learnset tasks and reloads only the active Pokémon's learnset.
- **Done when:** ✅ Swift 6 + Approachable Concurrency typecheck passes with 0 errors/0 warnings; throwaway Swift 6 driver verifies 4,378 learnset entries across 5 Pokémon (Bulbasaur, Pikachu, Eevee, Mew, Smeargle) × all 16 `GameVersion`s and all 9 languages against `DB_PM_MV*` with 0 mismatches.

#### Phase 6: Moves [1–2 d] ✅ done 2026-12-11
- `Features/Moves/Move.swift`: `MoveCategory` (`1...3`, `MV_Category_*`), `MoveTMHMKind` (`.tm`, `.hm`, `.none`), `Move` model loading all 728 moves (`DB_MV_Basic` joined with `ID_MV_Name`, `ID_ID_Type`, `ID_MV_Category`, `ID_MV_Des`, and Gen 1–7 `ID_LV_Name`), and `MoveLearner` lazily querying `DB_PM_MV<version>` (using `LEFT JOIN ID_LV_Name` so Gen 7's `LV_ID = 0` evolution-learned moves resolve cleanly to `"Evolution"` instead of being dropped; mirrored in `PokemonLearnset.swift`).
- `Features/Moves/MoveFilters.swift`: 5 `FilterGroup`s (Type `.popUp`, Category `.checkboxes` with icons, Generation 1–7 `.checkboxes`, Target/Range 1–9 `.popUp` with `MV_Range_*` icons, TM/HM `.popUp`) + 4 `RangeFilter`s (Power `0...250`, Accuracy `0...100`, PP `1...40`, Priority `-7...5`) + search (Name, ID, TM/HM, Description). *(Note: `DB_MV_Basic` has no `ID_ID_Flag` link columns in `pokedex.sqlite`, matching `Form_Dex_MV`'s actual filter set.)*
- `Features/Moves/MoveDetailViewController.swift`: `DetailStackView` detail pane with `#ID`/Gen badges, Name, `TypeBadgeView`, Category icon + label, `StatsGridView` (Power, Accuracy, PP, Priority, `MV_Range_*` targeting diagram, Gen 1–7 TM/HM numbers), Description section, and lazy version-filtered **Learned By** section (`LearnMethodCategory` `NSSegmentedControl` + sortable `DetailTable` `MoveDetailLearners` linking to **Pokémon**).
- `Features/Moves/MoveModuleController.swift` & `App/PokeDexConfiguration.swift`: sortable, hideable, autosaved `ListTable<Move>` (`MoveList`: 9 visible + 2 hideable columns, custom `TypeBadgeView` cell) + `GameVersion` toolbar `NSPopUpButton` accessory; wired `.move` module and updated 9-language `Localizable.xcstrings`.
- **Done when:** ✅ Swift 6 + Approachable Concurrency typecheck passes with 0 errors/0 warnings; throwaway Swift 6 driver verifies all 728 moves across all 9 languages, 48 filter/range/search checks against `Form_Dex_MV` SQL, and 23,419 learners across 5 moves × 16 `GameVersion`s with 0 mismatches.

#### Phase 7: Abilities [1 d] ✅ done 2026-12-11
- `Features/Abilities/Ability.swift`: `AbilitySlot` (`.slot1`, `.slot2`, `.hidden`), `Ability` model loading all 233 valid abilities (`DB_AB_Basic WHERE AB_ID <> -1` joined with `ID_AB_Name`, `ID_AB_Trigger`, `ID_AB_Target`, `ID_AB_EffectOn`, and `ID_AB_Des` with English fallback for empty Korean tag cells), and `AbilityBearer` querying `DB_PM_Basic` (`Ability1_ID`, `Ability2_ID`, `AbilityH_ID`).
- `Features/Abilities/AbilityFilters.swift`: 4 `FilterGroup`s matching `Form_Dex_AB` (Generation 3–7 `.checkboxes`, Trigger 1–12 `.popUp`, Target 1–6 `.popUp`, Effect On 1–7 `.popUp`) + multi-field search (Name, Description, Trigger/Target/Effect On, ID).
- `Features/Abilities/AbilityModuleController.swift` & `App/PokeDexConfiguration.swift`: sortable/autosaved `ListTable<Ability>` (`AbilityList`) + `EntryDetailViewController` displaying metadata stats, full description, and 3 separate `DetailTable` sections (`AbilityDetailSlot1`, `AbilityDetailSlot2`, `AbilityDetailHidden`) cross-linking to **Pokémon**; wired `.ability` module and added 9-language `Localizable.xcstrings` entries.
- **Done when:** ✅ Swift 6 + Approachable Concurrency typecheck passes with 0 errors/0 warnings; throwaway Swift 6 driver verifies all 233 abilities across all 9 languages, 33 filter/search checks against `Form_Dex_AB` SQL, and all 2,304 Pokémon bearer links (Slot 1 = 1,051, Slot 2 = 487, Hidden = 766) with 0 mismatches.

#### Phase 8: Items [1–2 d] ✅ done 2026-12-11
- `Features/Items/Item.swift`: `ItemBagPocket` (7 active pockets `1, 2, 3, 5, 6, 7, 8` with `IT_Bag_*` icons), `Item` loading all 728 valid items (`DB_IT_Basic WHERE IT_IsValid = 1` joined with `ID_IT_Name` and `ID_IT_Des`), and `ItemEvolution` querying `DB_PM_Evo` (`PM_EvoType_ID IN (3, 7, 18, 19, 20, 21, 28)`) for item-triggered evolutions. *(Note: `DB_IT_Basic` has no `Fling Power` column and 0 valid `IT_Bag_ID = 4` TM/HM rows, matching `Form_Dex_IT`.)*
- `Features/Items/ItemFilters.swift`: Bag Pocket icon checkboxes, Generation 1–7 `.allOf` checkboxes, 5 usage/property toggles (`In Battle`, `Out of Battle`, `One-Time`, `Held Effect`, `Evolution Related`), `Price` `RangeFilter` (`0...60000`), and multi-field search.
- `Features/Items/ItemModuleController.swift` & `App/PokeDexConfiguration.swift`: sortable/autosaved `ListTable<Item>` (`ItemList`: 8 visible + 3 hideable columns) + `EntryDetailViewController` displaying `IT_Big` artwork (hidden gracefully when absent), buy/sell prices, generations, usage flags, full description, and **Evolution** `DetailTable` (`ItemDetailEvolutions`) cross-linking to **Pokémon**; wired `.item` module and added 20 9-language keys to `Localizable.xcstrings` (48 keys total).
- **Done when:** ✅ Swift 6 + Approachable Concurrency typecheck passes with 0 errors/0 warnings; throwaway Swift 6 driver verifies all 728 items across all 9 languages, 23 filter/range/search checks against `Form_Dex_IT` SQL, and all 116 item-triggered evolution links across 76 items with 0 mismatches.

### Group C: Reference Charts

#### Phase 9: Type Effectiveness & Nature Effectiveness charts [1–2 d] ✅ done 2026-12-11
- `Data/Nature.swift`: `BerryFlavor` (`spicy`, `sour`, `sweet`, `dry`, `bitter`) and `Nature` model loading all 25 natures (`DB_NO_NT` joined with `ID_NT_Name` across all 9 languages) with increased/decreased stats (`+10%` / `−10%`), neutral status, and liked/disliked Berry flavors.
- `Features/Charts/TypeEffectivenessViewController.swift` & `TypeEffectivenessModuleController.swift` (`.singlePane`): interactive 18×18 matrix (`DB_NO_VS` Normal / `DB_NO_VS_I` Inverse toggled by `NSSegmentedControl`), hover/click row & column highlighting, accessible color + numeric badges (`2×`, `½×`, `0×`), live matchup readout, and a **Dual-Type Defender Inspector** (`4×`, `2×`, `½×`, `¼×`, `0×`); reloads automatically on `GameLanguage` changes.
- `Features/Charts/NatureEffectivenessViewController.swift` & `NatureEffectivenessModuleController.swift` (`.singlePane`): sortable, searchable, autosaved `ListTable<Nature>` (`NatureList`) displaying `#`, Name, Increased (`+10%`), Decreased (`−10%`), Liked/Disliked Berry flavors, and per-stat modifier columns (`ATK`…`SPD`), reloading on `GameLanguage` changes.
- Wired `.typeEffectiveness` and `.natureEffectiveness` in `PokeDexConfiguration.swift` and added 16 9-language keys to `Localizable.xcstrings` (64 keys total).
- **Done when:** ✅ Swift 6 + Approachable Concurrency typecheck passes with 0 errors/0 warnings; throwaway Swift 6 driver verifies all 324 Normal + 324 Inverse multipliers, 18×9 localized type names, and all 25×9 natures (stat modifiers & Berry flavors) against `DB_NO_VS`, `DB_NO_VS_I`, and `DB_NO_NT` with 0 mismatches.

### Group D: Calculators (Pure `nonisolated` Engines + `.singlePane` UI)

#### Phase 10: Move Effectiveness & Target Speed Calculators [1–2 d] ✅ done 2026-12-11
- `Features/Calculators/MoveEffectivenessCalculator.swift`: pure `nonisolated` `MoveEffectivenessEngine` + `MoveCoverageTarget.loadAll(in:language:)` loading all 2,304 `(Pokémon, Ability)` profiles from `DB_PM_AdvVSType` (or 1,051 deduplicated Pokémon forms when abilities are off / Inverse Battle is active) to evaluate best attacking multipliers across 1–4 chosen move types.
- `Features/Calculators/MoveEffectivenessViewController.swift` & `MoveEffectivenessModuleController.swift` (`.singlePane`): 4 move-type pickers, Normal/Inverse toggle, Include Abilities checkbox, 5-segment coverage filter bar (`All`, `Super Effective`, `Neutral`, `Resisted`, `No Effect` with live counts & percentages), and sortable/searchable `ListTable<MoveCoverageEntry>` (`MoveEffectivenessResults`) cross-linking to **Pokémon** and **Abilities**.
- `Features/Calculators/TargetSpeedCalculator.swift`: pure `nonisolated` `SpeedCalculatorEngine` (Gen 3–7 Speed stat formula, stat stages `−6…+6`, Choice Scarf / Quick Powder / Iron Ball, Swift Swim / Chlorophyll / Unburden / Quick Feet / Slow Start, Tailwind, Paralysis, Trick Room, and `minimumBaseSpeed`) + `SpeedPokemon.loadAll(in:language:)` loading all 1,051 forms.
- `Features/Calculators/TargetSpeedViewController.swift` & `TargetSpeedModuleController.swift` (`.singlePane`): target Pokémon preset or custom Base Speed, Level/IV/EV steppers, Nature/Stage/Item/Ability/Field controls, configurable Opponent Benchmark, live Effective Speed & Min Base Speed readouts, turn-order filter segments (`All`, `Moves First`, `Speed Tie`, `Moves After`), and sortable/searchable `ListTable<SpeedComparisonRow>` (`TargetSpeedResults`) cross-linking to **Pokémon**.
- Wired `.moveEffectiveness` and `.speedCalculator` in `PokeDexConfiguration.swift` and added 22 9-language keys to `Localizable.xcstrings` (86 keys total).
- **Done when:** ✅ Swift 6 + Approachable Concurrency typecheck passes with 0 errors/0 warnings; throwaway Swift 6 driver verifies 2,304 ability-aware & 1,051 base-type coverage evaluations (including Wonder Guard Shedinja & Inverse Battle) and exact Speed/Trick Room/minimum-base-speed calculations across all 1,051 Pokémon with 0 mismatches.

#### Phase 11: IV Calculator & Catch Rate Calculator [1–2 d] ✅ done 2026-12-11
- `Features/Calculators/IVCalculator.swift`: pure `nonisolated` `IVCalculatorEngine` (Gen 3–7 stat formula including Shedinja `BS_HP = 1` → HP `1`, multi-level observation intersection across `0…31`, and exact Gen 3–7 Hidden Power type derivation) + `IVPokemon.loadAll(in:language:)` loading all 1,051 forms.
- `Features/Calculators/IVCalculatorViewController.swift` & `IVCalculatorModuleController.swift` (`.singlePane`): Pokémon & Nature pickers, dynamic multi-level observation rows (Level + 6 observed stats + 6 EVs), impossible stat flagging, 6-stat IV range breakdown, and wrapping Hidden Power `TypeBadgeView` pills; cross-links to **Pokémon**.
- `Features/Calculators/CatchRateCalculator.swift`: pure `nonisolated` `CatchRateEngine` covering all 27 Poké Balls (`PokeBall_01`…`27` mapped 1-to-1 to `DB_IT_Basic` `IT_Bag_ID = 3`), Gen 6–7 shake + Critical Capture probabilities, Heavy Ball weight tiers, Beast Ball Ultra Beast bonus, Moon/Net/Dive/Nest/Repeat/Timer/Dusk/Quick/Fast/Level/Lure/Love/Dream conditions, and 50%/90%/99% throw counts.
- `Features/Calculators/CatchRateViewController.swift` & `CatchRateModuleController.swift` (`.singlePane`): Pokémon selector with catch rate & weight readout, Foe/Self Level & Turn steppers, Remaining HP % slider + `1%` button, Status picker + `StatusBadgeView`, conditional checkboxes, and sortable/searchable `ListTable<CatchRateBallResult>` (`CatchRateBallResults`) showing all 27 Poké Balls with icons and clickable links to **Items**.
- Wired `.ivCalculator` and `.catchRate` in `PokeDexConfiguration.swift` and added 9 9-language keys to `Localizable.xcstrings` (95 keys total).
- **Done when:** ✅ Swift 6 + Approachable Concurrency typecheck passes with 0 errors/0 warnings; throwaway Swift 6 driver verifies Shedinja HP = 1, Lv.1/Lv.50/Lv.100 exact stats, multi-level IV narrowing, Hidden Power types, all 27 Poké Balls × 9 languages, and Catch Rate probabilities with 0 mismatches.

#### Phase 12: Breeding Chain Calculator [1–2 d] ✅ done 2026-12-11
- `Features/Calculators/BreedingChainCalculator.swift`: pure `nonisolated` `BreedingChainEngine` (shortest-path reverse BFS from target Pokémon across shared breedable Egg Groups, filtering out Mega, Female-only, Genderless, and Undiscovered/Ditto parents, enforcing male+female-capable intermediate bridges, and computing combined single-father matches for 2–4 selected Egg Moves) + `BreedingChainData` SQL loaders over `DB_PM_Basic` and `DB_PM_MV<version>` (`LV_ID = 301`).
- `Features/Calculators/BreedingChainViewController.swift` & `BreedingChainModuleController.swift` (`.singlePane`, with `GameVersion` toolbar `NSPopUpButton` accessory): target Pokémon picker filtered to Pokémon with Egg Moves in the active version, Egg Groups readout, 1–3 Max Steps selector, 1–4 Egg Move pickers, cancellable off-main-thread BFS `Task` with spinner/status bar, and sortable/searchable `ListTable<BreedingChain>` (`BreedingChainResults`) cross-linking to **Pokémon** and **Moves**.
- Wired `.breedingChain` in `PokeDexConfiguration.swift` (completing exhaustive routing across all 11 modules) and added 17 9-language keys to `Localizable.xcstrings` (112 keys total).
- **Done when:** ✅ Swift 6 + Approachable Concurrency typecheck passes with 0 errors/0 warnings; throwaway Swift 6 driver verifies single-step, 2-step bridge, and combined multi-move chains (Marill Belly Drum + Aqua Jet, Eevee Wish, Ferroseed Stealth Rock + Leech Seed) against `DB_PM_MV28` with all Egg Group & gender-ratio invariants holding.

### Group E: Polish

#### Phase 13: Mac integration, Accessibility, Localization & App Icon [1–2 d] ✅ done 2026-12-11
- **State restoration & keyboard navigation (`DexAppKit`):** verified `DexMainWindowRestoration` (`NSWindowRestoration`) persists/restores active module, selected entry, back/forward history, `lastEntryIDs`, and per-module `searchTexts` across relaunches, alongside `PokeSettings.shared.gameVersion` persistence, `⌥⌘1`–`⌥⌘3` pane focus, `⌘[`/`⌘]` history, `⌘F` search, and trackpad/mouse navigation.
- **VoiceOver accessibility audit:** verified VoiceOver labels on `TypeBadgeView`, `StatusBadgeView`, `BaseStatBarsView`, `PokemonTypeMatchupsView`, `TypeEffectivenessViewController`, and `PokemonDetailViewController.artworkView`; added missing VoiceOver labels to `PokemonDetailViewController.shapeView` (`PM_Shape_*`), `MoveDetailViewController.categoryIconView` (`MV_Category_*`), and `MV_Range_*` targeting diagrams.
- **Localization audit:** verified 100% 9-language (`en`, `zh-Hans`, `zh-Hant`, `ja`, `ko`, `de`, `fr`, `it`, `es`) coverage across `Localizable.xcstrings` (112 keys) and `Dex.xcstrings` (166 keys, removing 2 empty auto-extracted placeholder stubs), with 0 missing `String(localized:)` keys in Swift source.
- **App Icon (`Assets.xcassets/AppIcon.appiconset`):** statically extracted the Poké Ball icon from `PokeDex.exe`'s PE `RT_ICON` resource (`16×16` through `256×256` 32bpp RGBA) and populated all 10 macOS icon slots (`16×16` through `512×512@2x`, verified exact pixel dimensions).
- **Done when:** ✅ Swift 6 + Approachable Concurrency typecheck passes with 0 errors/0 warnings; all 9 languages have 0 missing keys; all 10 AppIcon PNGs and VoiceOver / state-restoration integrations verified.

**Total: 15 phases (G1–G2 + Phases 1–13), ~20–26 working days.**

---

## 4. WinForms → AppKit Mapping

| WinForms (`PokeDex.exe`) | AppKit (`Poke Dex` on `DexAppKit`) |
|---|---|
| `Form_Main` 13 launcher buttons | `DexSidebarViewController` (`NSOutlineView`, 3 titled sections, 12 modules) |
| `_Menu_GameID*` (16 Game Versions) | `View ▸ Game Version` submenu + compact toolbar `NSPopUpButton` |
| `_Menu_Lang_*` (9 Languages) | `View ▸ Game Data Language` + Settings window (`⌘,`) |
| `_Menu_Wiki_*` (8 Online Wikis) | `Help` menu external links |
| `Form_Dex_PM` + `Form_Dex_PMS` | Single consolidated **Pokémon** module (extra columns toggleable) |
| `DataGridView` | View-based `NSTableView` (`ListTable` / `DetailTable`) with sorting, column menu, autosave |
| Localized bitmap text (`Type_*`, `PM_BSEV`, `Stat_*`) | Native Retina `TypeBadgeView`, `BaseStatBarsView`, `StatusBadgeView` |
| `Form_Other_*` & `Form_App_*` | Embedded `.singlePane` modules |
| `NumericUpDown` (EV/IV/Level/Stage) | `NSTextField` + `NSStepper` (and `NSSlider` for Catch Rate HP %) |

---

## 5. Risks & Open Questions
- **RC4 database password (G1):** `DontStealMyWork!` is a decoy and the real password is built at runtime in obfuscated IL. G1 must extract it statically via `python3 -I` without running `PokeDex.exe`.
- **Dotfuscator string obfuscation (G2):** `PokeDex.exe` encrypts `#US` strings. Our pure-Python decoder already recovered all 3,339 strings; G2 must also trace method bodies cleanly to pair SQL fragments with their forms and verify calculator formulas.
- **Unimplemented Damage Calculator (`AppDC`):** `_Button_AppDC` exists on `Form_Main` and `Lang_AppDC` exists in `Language.*.resources`, but no `Form_App_DamageCalculator` name appears in `#US` and `e.resources` is empty. G2 will inspect `_Button_AppDC`'s click handler in IL to confirm whether it is a dead stub (omit) or opens a hidden form.
- **`GameLanguage` `_0`…`_8` column order (G1):** Must be verified directly from `pokedex.sqlite` before assuming `DexAppKit`'s `GameLanguage` raw values match.
- **`DB_PM_MV` query performance (Phase 5 & 12):** Learnsets span 16 game versions × 1,051 Pokémon × 700+ moves. Check in G1 whether `DB_PM_MV` has indexes on `(PM_ID, Game_ID)` and `(MV_ID, Game_ID)`; if not, verify query latency in Swift and build lightweight in-memory indexes only if needed (e.g. for Breeding Chain BFS).
- **Licensing:** Data and artwork belong to Nintendo / Creatures Inc. / GAME FREAK inc. and the original Dex author. Keep for personal use.

---

## 6. Milestones
| Milestone | Phases | Done when |
|---|---|---|
| M0 Groundwork | G1–G2 | ✅ Plain `pokedex.sqlite`, verified schema & language map, `Dex.xcstrings`, asset catalogs, SQL dumps & color palette |
| M1 Foundation | 1–2 | ✅ `DexAppKit` extensions done, clean Swift 6 `nonisolated` Xcode project, shared Retina badges & stat bars |
| M2 Core Pokédex | 3–8 | ✅ Pokémon (list, detail, lazy learnsets), Moves, Abilities, and Items pass literal-SQL checks across all 9 languages |
| M3 Reference Charts | 9 | ✅ Type Effectiveness (Normal/Inverse) and Nature Effectiveness charts verified |
| M4 Calculators | 10–12 | ✅ Move Effectiveness, Target Speed, IV, Catch Rate, and Breeding Chain verified against exe formulas |
| M5 Polish | 13 | ✅ State restoration, VoiceOver, 9-language localization, and App Icon complete |
