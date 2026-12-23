# MH4G Dex Port Plan

Port of the Windows app `MH4G Dex.exe` (v1.0 Build 7, 2016-10-07) to a native **macOS** app in the Xcode project at `Xcode/`. Paths in this plan are relative to this folder (`MH4G Dex/` in the repo).

- **Source:** `Windows/MH4G Dex.exe`, a 32-bit WinForms app obfuscated with Dotfuscator, reading SQLite through System.Data.SQLite.
- **Target:** `Xcode/MH4G Dex.xcodeproj`, macOS only, minimum **macOS 26 Tahoe**. Swift 6 language mode with `nonisolated` default isolation and upcoming features (`NonisolatedNonsendingByDefault`, `InferIsolatedConformances`, `MemberImportVisibility`), matching `Packages/DexKit` and `MHXX Dex` / `MHRS Dex` / `Poke Dex`.
- **Shared packages:** `Packages/DexKit` (`DexAppKit` + `MHDexKit`).
- **UI:** AppKit built in code, reusing `DexAppKit` (`DexMainWindowController`, `DexNavigator`, `DexWindowContext`, `DexAppContext`, `DexAboutInfo`, `EntryListViewController`, `EntryDetailViewController`, `EntryTreeListViewController`, `FilterViewController`, `DexSettingsRow`, state restoration hooks).

---

## 1. Evidence summary (static analysis of `Windows/`)

| Fact | Evidence |
|---|---|
| Database is disguised & RC4-encrypted | `System.Data.SQLite.Linq.dll` (5.25 MB, 5,127 pages × 1,024 bytes). Password stored across int32 FieldRVA arrays starting at `0xd27a00`: `cURSE!uR!fAMILY!iF!u!hACKED!tHIS!!`. System.Data.SQLite legacy RC4 codec. |
| Schema | **80 tables**, 9 language columns (`_0`…`_8`: en, zh-CN, zh-TW, ja, ko, de, fr, it, es), **0 empty language columns**. |
| UI strings | `Windows/Language/Language.*.resources`: **232 keys × 9 languages**. |
| Game icons | `MH4G_Dex.Resource Image.resources` + launcher `w.resources`: **2,734 images** (21 `Module_*` icons). |
| Equipment pictures | `System.Data.SQLite.EF6.dll` (57.1 MB, assembly `Image_MH4G_ImgFile`): **2,593 pictures (56.2 MB)** across `WpnImg` (997), `AmrImgM` (615), `AmrImgF` (617), `FelyWpnImg` (184), `FelyAmrImg` (180). |
| Weapon upgrade tree | Hard-coded in MethodDef `0x06000108` (83,615 bytes) filling `TreeNode[]` indexed by `Wpn_ID`, starting at `IL_0024` after a Dotfuscator switch prologue. |
| 21 modules | `Mon`, `Wpn`, `Amr`, `Skl`, `Jew`, `Itm`, `Qst`, `Loc`, `Gid`, `Ara`, `HHSong`, `FelyWpn`, `FelyAmr`, `FelyTeam`, `Hfh`, `Wwt`, `Vet`, `Cbo`, `Awd`, `Asb`, `Asf`. |

### 1.1 `DexKit` / `MHDexKit` reuse assessment

| Component | Status | Notes |
|---|---|---|
| `DexAppKit` (entire layer) | **100% reused** | Window chrome, sidebar, history, `DexWindowContext`, `DexAppContext`, `DexAboutInfo`, `EntryListViewController`, `EntryDetailViewController`, `EntryTreeListViewController`, `FilterViewController`, `DexSettingsRow`, state restoration, 9-language localizations. |
| `SlotsView` | **Reused as-is** | MH4G uses old-gen slot counts `0…3` (`◯◯–`), matching `MHXX Dex`. |
| `Sharpness` / `SharpnessView` | **Reused as-is** | 14-digit 7-color sharpness encoding + Sharpness +1 flag (`SharpP1`). |
| `ResistanceShade` / `ResistanceRow` | **Reused as-is** | Same `Stat_01`…`Stat_05` icons and shading ramp. |
| `EquipmentPicturesView` / `BadgeView.rarity(_:)` | **Reused as-is** | Same display strip and localized rarity badge. |

---

## 2. Phases

Each phase is sized at about **1–2 days**. Build-check on macOS with Xcode 27+ (or `swiftc -swift-version 6 -warnings-as-errors`) and verify queries against `mh4g.sqlite` via throwaway scripts.

### M0: Groundwork

- **G1: Data, strings, images, and weapon tree [1 d]** ✅ done 2026-12-22
  - `Tools/decrypt_db.py` → `Xcode/MH4G Dex/Resources/mh4g.sqlite` (5,127 pages).
  - `Tools/dump_schema.py` → `Tools/schema.md` (80 tables, 0 empty language columns).
  - `Tools/extract_strings.py` → `Xcode/MH4G Dex/Resources/Dex.xcstrings` (232 keys × 9 languages).
  - `Tools/extract_images.py` → `GameImages.xcassets` (2,734 icons) and `EquipmentImages.xcassets` (2,593 pictures, 56.2 MB).
  - `Tools/extract_weapon_tree.py` → `Xcode/MH4G Dex/Resources/WeaponTree.json` (1,712 weapons with upgrades, 1,930 upgrade links).
  - **Verification:** `DB_Wpn.Child` count mismatches: **0** across all 2,331 weapons.
  - **Done when:** ✅ all resources extracted and `WeaponTree.json` matches `DB_Wpn.Child` with 0 mismatches.

### M1: Foundation

- **Phase 1: Scaffold `MH4G Dex.xcodeproj` & App shell [1 d]** ✅ done 2026-12-22
  - Create `Xcode/MH4G Dex.xcodeproj` (Xcode 27 `project.xcproj`, Swift 6, `nonisolated`, macOS 26.0, linking `Packages/DexKit`).
  - Create `MH4GDexApp.swift` (`MH4GDexConfiguration` using `DexAboutInfo`), `Module.swift` (21 modules across sidebar sections), `Assets.xcassets`, `Localizable.xcstrings`, and shared scheme.
  - **Done when:** ✅ `MH4G Dex` compiles cleanly in Swift 6 mode (`-warnings-as-errors`) with all 21 module icons and localized titles verified.

### M2: Core Modules

- **Phase 2: Items (list & detail) [1–2 d]** ✅ done 2026-12-22
  - `DB_Itm` (1,913 items), rarity filter, and 18 cross-link detail sections (combinations, Wyporium trades, Veggie Elder, gathering, monster drops, quest rewards, Guild Quests, Arena Quests, Hunters for Hire, Meownster Hunters, weapons, armor, decorations, Palico gear).
  - **Done when:** ✅ compiles cleanly in Swift 6 (`-warnings-as-errors`) and all 18 detail JOIN queries match base table row counts with 0 mismatches.
- **Phase 3: Monsters (hitzones, ailments, traps & drops) [1–2 d]** ✅ done 2026-12-22
  - `ID_Mon_Name` (106 monsters, IDs 1–106), `DB_Mon_Weak` (847 hitzones with `MonPart_*` part maps and element shading), `DB_Mon_Ail` (742 ailment tolerances), `DB_Mon_Trap` (530 trap/item effectiveness rows), ranked `DB_ItmtoMon` (4,336 drops across Low/High/G), and quest appearances (`DB_Qst`).
  - **Done when:** ✅ compiles cleanly in Swift 6 (`-warnings-as-errors`) and all detail JOIN queries match base table counts with 0 mismatches.
- **Phase 4: Weapons (tree, list, filters, detail) [2 d]** ✅ done 2026-12-22
  - All 14 weapon classes (`DB_Wpn`, 2,331 weapons + `DB_Wpn_Gun`, 12,116 bowgun ammo rows + `DB_HHSongtoWpn`, 836 melody links), `WeaponTree.json`, Sharpness + Handicraft `+0/+1`, Bowgun ammo & Rapid Fire/Crouching Fire, Bow coatings, Charge Blade / Switch Axe phials, Insect Glaive kinsect type, `WpnImg` pictures (997/997), and state restoration.
  - **Done when:** ✅ compiles cleanly in Swift 6 (`-warnings-as-errors`) and all weapon/ammo/melody/material JOIN queries match base table counts with 0 mismatches.
- **Phase 5: Armor (list, filters, detail) [1–2 d]** ✅ done 2026-12-22
  - `DB_Amr` (3,119 pieces), Part/Class (Blademaster/Gunner)/Gender/Rarity (`1–10`)/Slots (`0–3`)/Skill Tree A & B filters, `ResistanceShade`, `EquipmentPicturesView` (`AmrImgM`/`AmrImgF`), skills (`DB_SklTreetoAmr`, 11,770 rows), materials (`DB_ItmtoAmr`, 11,656 rows), and same-set pieces with totaled defense & resistances.
  - **Done when:** ✅ compiles cleanly in Swift 6 (`-warnings-as-errors`) and all armor/skill/material JOIN queries and assets match base tables with 0 mismatches.
- **Phase 6: Skills & Decorations [1 d]** ✅ done 2026-12-22
  - `DB_Skl` (278 skills across 144 skill trees), `DB_CompSkl` (55 compound skill relations across 24 compound skills / 52 component skills, bidirectional links in skill detail), and `DB_Jew` (325 decoration recipes across 289 items, numbering 36 dual-recipe decorations and formatting 87 relic-only `Price <= 0` entries as `–`, `DB_SklTreetoJew` 509 rows, `DB_ItmtoJew` 633 rows).
  - **Done when:** ✅ compiles cleanly in Swift 6 (`-warnings-as-errors`) and all skill/compound/decoration JOIN queries match base tables with 0 mismatches.
- **Phase 7: Quests (list, filters, detail) [1–2 d]** ✅ done 2026-12-22
  - `DB_Qst` (572 quests) with Key/Urgent toggle, Level group (`1–11` covering Caravan/G. Hall/DLC `12–41`), Type (`1–6`), Location (`1–20`), and Monster (`Minions` + large monsters + Unstable/Frenzy/Apex) filters, 8 monster/intruder icon slots (`Mon_S_000`…`109`), and 13,012 reward rows (`DB_ItmtoQst` lines A/B/C, annotating regional DLC variants `E`/`J`/`K`).
  - **Done when:** ✅ compiles cleanly in Swift 6 (`-warnings-as-errors`) and all quest/reward JOIN queries match base tables with 0 mismatches.

### M3: Secondary Modules

- **Phase 8: Locations, Guild Quests & Arena Quests [1–2 d]** ✅ done 2026-12-22
  - Locations (`ID_Loc_Name` 1–20, `DB_ItmtoLoc` 4,422 rows + maps `Loc_01`…`19` + Rank/Area/Type/`⌥⌘F` item filters + location quests).
  - Guild Quests (`DB_ItmtoGid` 4,542 rows across 24 monsters, level tier picker `Lv. 1–15`…`136–140`, `⌥⌘F` item filter, Base/Monster/Line 2 reward tables + Monsters link).
  - Arena Quests (`DB_Ara` 40 quests, `DB_Ara_Wpn` 200, `DB_Ara_Amr` 1,000, `DB_Ara_ItmBox` 2,454, `DB_Ara_Itm` 248, adaptive A–E gear sets view).
  - **Done when:** ✅ compiles cleanly in Swift 6 (`-warnings-as-errors`) and all location/guild-quest/arena JOIN queries match base tables with 0 mismatches.
- **Phase 9: Horn Melodies, Palico Gear & Meownster Hunters [1–2 d]** ✅ done 2026-12-22
  - Hunting Horn Melodies (`DB_HHSong` 75 melodies, `HHNote_1`…`8` icons, Note & Category filters, sheet-music/rank sort, `DB_HHSongtoWpn` 836 weapon links).
  - Palico Weapons (`DB_FelyWpn` 184, `DB_ItmtoFelyWpn` 384, Cutting/Blunt filter, melee/ranged/affinity/element/defense, `FelyWpnImg_001`…`184`) & Palico Armor (`DB_FelyAmr` 349, `DB_ItmtoFelyAmr` 708, Head/Body filter, resistances with `ResistanceShade`, `Target_ID`, `HP`, `FelyAmrImg_001`…`180`).
  - Meownster Hunters (`DB_FelyTeam` 67 routes, `DB_ItmtoFelyTeam` 193 rewards, Rank/Distance/Location filters, reward-name search, Monster & Item links).
  - **Done when:** ✅ compiles cleanly in Swift 6 (`-warnings-as-errors`) and all melody/Palico/Meownster JOIN queries match base tables with 0 mismatches.
- **Phase 10: Hunters for Hire, Wyporium Trade, Veggie Elder, Combinations & Awards [1–2 d]** ✅ done 2026-12-23
  - Hunters for Hire (`DB_Hfh` 130 quests, `DB_ItmtoHfh` 2,473 rewards across Location/Success lines A/B, Level/Location/Monster filters, Monsters & Item links).
  - Wyporium Trade (`DB_ItmtoWwt` 128 trades, `.singlePane` full-width table with inline Item & Quest links).
  - Veggie Elder (`DB_ItmtoVet` 362 trades, `.singlePane` full-width table with Location filter and inline Item & Location links).
  - Combinations (`DB_ItmtoCbo` 168 recipes, `.singlePane` with success-rate shading & inline Item links) & Awards (`ID_Awd_Name`/`ID_Awd_Des` 180 medals with `Awd_001`…`180` icons & description column, `.singlePane`).
  - **Done when:** ✅ compiles cleanly in Swift 6 (`-warnings-as-errors`) and all Phase 10 JOIN queries match base tables with 0 mismatches.

### M4: Set Tools

- **Phase 11: Armor Set Builder (`Asb`) & My Talisman [2 d]** ✅ done 2026-12-23
  - `.mh4gset` `NSDocument` (`com.github.arkadeleon.mh4g-dex.armorset`) with autosave, Versions, undo, `DexAppContext`, MH4G points-based skill calculator (Torso Up `SklTree_ID = 1`), My Talisman manager (`TalismanStore` + `MyTalisman.csv` import/export), 31-integer Set Code import/export, live defense/resistances stats, and combined crafting materials.
  - **Done when:** ✅ compiles cleanly in Swift 6 (`-warnings-as-errors`, 67 files) and all Set Builder / Talisman SQL queries & `Info.plist` document types are verified.
- **Phase 12: Armor Set Finder (`Asf`) [2 d]** ✅ done 2026-12-23
  - Branch-and-bound solver (`ArmorSetFinder`) for MH4G points-based skills with Torso Up (`SklTree_ID = 1`), craftable-only decoration pool (`DB_Jew WHERE Price > 0`, 202 deduplicated jewels), Blademaster/Gunner & Gender filters, talisman pool (`TalismanStore`), armor/decoration blacklist (`ExclusionStore` + `ExclusionSheetViewController`), negative-skill avoidance (48 negative thresholds), cooperative cancellation, state restoration, live set preview, Set Code copy, and Open in Set Builder.
  - **Done when:** ✅ compiles cleanly in Swift 6 (`-warnings-as-errors`, 72 files, all 21/21 modules registered) and all Set Finder SQL queries are verified.

### M5: Polish

- **Phase 13: 9-language localization, accessibility & App Icon [1 d]** ✅ done 2026-12-23
  - Complete 9-language `Localizable.xcstrings` (275 keys × 9 languages, 0 missing translations), VoiceOver labels/tooltips audit (`FinderSkillActionCellView`), 10-size macOS `AppIcon.appiconset` extracted from `MH4G Dex.exe` `RT_ICON` (256×256 PNG → `16×16`…`512×512@2x`), and full Swift 6 `-warnings-as-errors` audit.
  - **Done when:** ✅ compiles cleanly in Swift 6 (`-warnings-as-errors`, 72 files, 0 warnings), 275 keys × 9 languages 100% translated, and 10/10 AppIcon PNGs verified.

---

## 3. Milestones

| Milestone | Phases | Status |
|---|---|---|
| M0 Groundwork | G1 | ✅ Done 2026-12-22 |
| M1 Foundation | 1 | ✅ Done 2026-12-22 |
| M2 Core | 2–7 | ✅ Done 2026-12-22 |
| M3 Secondary | 8–10 | ✅ Done 2026-12-23 |
| M4 Set tools | 11–12 | ✅ Done 2026-12-23 |
| M5 Polish | 13 | ✅ Done 2026-12-23 |
