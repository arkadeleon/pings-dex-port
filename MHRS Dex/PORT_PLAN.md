# MHRS Dex Port Plan

Port of the Windows app `MHRS Dex.exe` (v1.3 Build 6, 2023-07-13) to a native **macOS** app in the Xcode project at `Xcode/`. Paths in this plan are relative to this folder (`MHRS Dex/` in the repo).

- **Source:** `Windows/MHRS Dex.exe`, a 32-bit WinForms app obfuscated with Dotfuscator, reading SQLite through System.Data.SQLite.
- **Target:** `Xcode/MHRS Dex.xcodeproj`, macOS only, minimum **macOS 26 Tahoe**. Swift 6 language mode with `nonisolated` default isolation and upcoming features (`NonisolatedNonsendingByDefault`, `InferIsolatedConformances`, `MemberImportVisibility`), matching `Packages/DexKit` and `MHXX Dex` / `Poke Dex`.
- **Shared packages:** `Packages/DexKit` (`DexAppKit` + `MHDexKit`).
- **UI:** AppKit built in code, reusing `DexAppKit` (`DexMainWindowController`, `DexNavigator`, `DexWindowContext`, `EntryListViewController`, `EntryDetailViewController`, `EntryTreeListViewController`, `FilterViewController`, `DexSettingsRow`, state restoration hooks).

---

## 1. Evidence summary (static analysis of `Windows/`)

| Fact | Evidence |
|---|---|
| Database is disguised & RC4-encrypted | `System.Data.SQLite.Linq.dll` (5.5 MB). Password across three int32 FieldRVA arrays at offsets `0x6da000/30/60`: `Steal_My_Stuff_Then_Make_$Money$?`. 1024-byte pages, System.Data.SQLite legacy RC4 codec. |
| Schema | **69 tables**, 9 language columns (`_0`…`_8`: en, zh-CN, zh-TW, ja, ko, de, fr, it, es), **0 empty language columns**. |
| UI strings | `Windows/Language/Language.*.resources`: **246 keys × 9 languages**. |
| Game icons | `MHRS_Dex.Resource Image.resources` + launcher `n.resources`: **2,085 images** (18 `Module_*` icons). |
| Equipment pictures | `System.Data.SQLite.EF6.dll` (6.5 MB, assembly `Image_MHRS_ImgFile`): **1,656 pictures (5.9 MB)** across `WpnImg` (1,001), `AmrImgM` (172), `AmrImgF` (172), `PaliWpnImg` (157), `PaliAmrImg` (154). |
| Weapon upgrade tree | Hard-coded in MethodDef `0x060001C6` (146,927 bytes) filling `TreeNode[]` indexed by `Wpn_ID`, starting at `IL_002D` after a Dotfuscator switch prologue. |
| 18 modules (no `winbind.dll`) | `Itm`, `Wpn`, `Amr`, `Mon`, `Qst`, `Skl`, `Loc`, `Dco`, `RampSkl`, `RampDco`, `PaliWpn`, `PaliAmr`, `PaliTeam`, `HHSong`, `Cbo`, `Asb`, `Asf`, `Awd`. |

### 1.1 `DexKit` / `MHDexKit` reuse assessment

| Component | Status | Notes |
|---|---|---|
| `DexAppKit` (entire layer) | **100% reused** | Window chrome, sidebar, history, `DexWindowContext` DI, `EntryListViewController`, `EntryDetailViewController`, `EntryTreeListViewController`, `FilterViewController`, `DexSettingsRow`, state restoration, self-contained 9-language localizations. |
| `Sharpness` / `SharpnessView` | **Reused as-is** | `DB_Wpn.Sharp` uses the identical 14-digit 7-color encoding and `SharpP1` flag (0/1). |
| `ResistanceShade` / `ResistanceRow` | **Reused as-is** | Same `Stat_01`…`Stat_05` icons and shading ramp. Note: `DB_Amr` orders Ice before Thunder; align in SQL/decoder. |
| `EquipmentPicturesView` / `BadgeView.rarity(_:)` | **Reused as-is** | Same display strip and localized rarity badge. |
| `SlotsView` | **Extend in `MHDexKit`** | Old-gen uses slot count `0…3` (`◯◯–`). MHRS uses **tiered slots** (`Slot1..3` each `0…4`) plus weapon **Rampage slots** (`SlotR` `0…3`). Add a tiered `SlotLevelsView` (and `TableCell` helper) in `MHDexKit` while keeping `SlotsView` intact for `MHXX Dex`. |

---

## 2. Phases

Each phase is sized at about **1–2 days**. Build-check on macOS with Xcode 27+ (or `swiftc -swift-version 6` when `xcodebuild` is unavailable in sandbox) and verify queries against `mhrs.sqlite` via throwaway scripts.

### M0: Groundwork

- **G1: Data, strings, images, and weapon tree [1 d]** ✅ done 2026-12-22
  - `Tools/decrypt_db.py` → `Xcode/MHRS Dex/Resources/mhrs.sqlite` (5.3 MB, `integrity_check: ok`).
  - `Tools/dump_schema.py` → `Tools/schema.md` (69 tables, 0 empty language columns).
  - `Tools/extract_strings.py` → `Xcode/MHRS Dex/Resources/Dex.xcstrings` (246 keys × 9 languages).
  - `Tools/extract_images.py` → `GameImages.xcassets` (2,085 icons) and `EquipmentImages.xcassets` (1,656 pictures, 5.9 MB).
  - `Tools/extract_weapon_tree.py` → `Xcode/MHRS Dex/Resources/WeaponTree.json` (3,007 nodes, 3,567 links, 361 roots).
  - **Verification:** `DB_Wpn.Child` count mismatches: **0** across all 3,925 weapons; cross-type links: **0**; note 3 duplicate parent links in the original tree to handle in Phase 4.
  - **Done when:** ✅ all resources extracted and `WeaponTree.json` matches `DB_Wpn.Child` with 0 mismatches.

### M1: Foundation & `MHDexKit` Extension

- **Phase 1: Extend `MHDexKit` with tiered slots & scaffold `MHRS Dex.xcodeproj` [1 d]** ✅ done 2026-12-22
  - Added `SlotLevels`, `SlotLevelsView`, and `SlotLevelsCellView` (tiered slots 1–4 + optional Rampage slot 1–3) to `MHDexKit`, plus `TableCell.slotLevels(_:)` and `DetailStatView.slotLevels(_:)`.
  - Created `Xcode/MHRS Dex.xcodeproj` (Xcode 27 `project.xcproj`, Swift 6, `nonisolated`, macOS 26.0, linking `Packages/DexKit`).
  - Created `MHRSDexApp.swift`, `Module.swift` (18 modules across 5 sidebar sections), `AboutPanel.swift`, `Assets.xcassets`, and 9-language `Localizable.xcstrings`.
  - **Done when:** ✅ all 5 modules (`DexAppKit`, `MHDexKit`, `MHRS Dex`, `MHXX Dex`, `Poke Dex`) compile cleanly in Swift 6 mode with 0 errors and 0 warnings.

### M2: Core Modules

- **Phase 2: Items (list & detail) [1–2 d]** ✅ done 2026-12-22
  - `Features/Items/Item.swift`, `ItemDetail.swift`, `ItemModuleController.swift` (reusing `EntryListViewController` + `EntryDetailViewController` directly).
  - Lists 1,589 valid items (`DB_Itm.Valid = 1`, 0 missing `Itm_%03d_%02d` icons), Type (1–6) & Rarity (1–10) filters, and all 13 cross-link detail sections (combinations, gathering, monster drops, quest rewards, Meowcenaries, used in combinations, weapons, armor, decorations, Rampage skills, Rampage decorations, buddy weapons, buddy armor) — 100% row coverage verified against `mhrs.sqlite`.
- **Phase 3: Monsters (hitzones & drops) [1–2 d]** ✅ done 2026-12-22
  - `Features/Monsters/Monster.swift`, `MonsterDetail.swift`, `MonsterDetailViewController.swift`, `MonsterModuleController.swift`.
  - Lists 112 monsters (`ID_Mon_Name.Mon_ID >= 1`, 0 missing `Mon_S_%03d`/`Mon_B_%03d` icons), ranked `DB_ItmtoMon` drops (5,335 rows across Low/High/Master with `NSSegmentedControl`), `DB_Mon_Weak` hitzones (885 rows with element shading & ≥ 45 physical bold), and `DB_Qst` quest appearances (3,146 links across `Mon1..11_ID`).
- **Phase 4: Weapons (tree, list, filters, detail) [2 d]** ✅ done 2026-12-22
  - `Features/Weapons/Weapon.swift`, `WeaponDetail.swift`, `WeaponFilters.swift`, `WeaponListViewController.swift`, `WeaponDetailViewController.swift`, `WeaponModuleController.swift`.
  - All 14 weapon classes (3,925 weapons, 0 dropped, 3,925/3,925 `WpnImg` pictures matched), `WeaponTree.json` outline (3,007 parents, 3,564 deduplicated links), class-specific columns & filters (Sp.Atk, Rarity, Tiered & Rampage slots, Fully Upgraded, Melody, Shell Type, Phial, Bowgun Ammo + Rapid Fire, Bow Arc Shot), `SlotLevelsView`, `SharpnessView` (80-unit gauge + Handicraft `+0…+5`), Rampage skills, Hunting Horn melodies, bowgun ammo (`WpnAmmo_1..4`), bow coatings, and state restoration for selected weapon class.
- **Phase 5: Armor (list, filters, detail) [1–2 d]** ✅ done 2026-12-22
  - `Features/Armor/Armor.swift`, `ArmorFilters.swift`, `ArmorDetailViewController.swift`, `ArmorModuleController.swift` (reusing `EntryListViewController`).
  - Lists 1,331 valid pieces (`DB_Amr.Valid = 1`, 0 dropped, 1,331/1,331 `AmrImg_%03d_M`/`F` pictures & `Amr_%02d%02d` icons matched), Part/Rank/Gender (`MorF` 1/2/3)/Rarity/Tiered Slot/Skill A & B filters, `ResistanceShade` (aligning Ice/Thunder order), `SlotLevelsView`, skills (`SklTree_%02d`), materials, and `Series`-grouped sets (292 sets) with summed defense & resistance totals.
- **Phase 6: Skills, Decorations & Rampage [1–2 d]** ✅ done 2026-12-22
  - `Features/Skills/Skill.swift`, `SkillModuleController.swift`; `Features/Decorations/Decoration.swift`, `DecorationModuleController.swift`; `Features/Rampage/RampageSkill.swift`, `RampageSkillModuleController.swift`, `RampageDecoration.swift`, `RampageDecorationModuleController.swift` (all reusing `EntryListViewController` + `EntryDetailViewController`).
  - Covers 147 level-based skills (458 levels + decorations & armor cross-links), 244 valid decorations (Lv1–4 slot filter + skills & 804 material rows), 280 valid Rampage skills (materials, Rampage decorations, & weapons), and 34 valid Rampage decorations (Lv1–3 slot filter + skill & 39 material rows), 0 missing icons.
- **Phase 7: Quests (list, filters, detail) [1–2 d]** ✅ done 2026-12-22
  - `Features/Quests/Quest.swift`, `QuestFilters.swift`, `QuestDetail.swift`, `QuestModuleController.swift` (reusing `EntryListViewController` + `EntryDetailViewController`).
  - Lists all 656 quests (`DB_Qst`), Category (`V`/`H`/`H M`/`A`/`FC`/`DLC` checkboxes), Key/Urgent toggle, Star Level (`1…48`), Type (`QstType_1…7`), Location (13), and Monster (`Deliver` / `Minions` / 78 large monsters) filters, 4 target + 6 intruder icon columns (`Mon_S_%03d`), and detail panels for monsters and 6,280 reward rows (`DB_ItmtoQst`).

### M3: Secondary Modules

- **Phase 8: Locations & Horn Melodies [1 d]** ✅ done 2026-12-22
  - `Features/Locations/Location.swift`, `LocationDetailViewController.swift`, `LocationModuleController.swift`: 13 locations with primary & sub-level 200×200 maps (`Loc_%02d_1`/`_2`), ranked Low/High/Master gathering (`DB_ItmtoLoc`, 1,279 rows) with inline `⌥⌘F` & link-navigation item filtering, and location quests.
  - `Features/HornMelodies/HornMelody.swift`, `HornMelodyModuleController.swift`: 28 Hunting Horn melodies (`DB_HHSong`) with duration, descriptions, and 837 playable Hunting Horn cross-links (`DB_WpntoHHSong`).
- **Phase 9: Buddy Gear & Meowcenaries [1–2 d]** ✅ done 2026-12-22
  - `Features/Buddy/PalicoWeapon.swift`, `PalicoArmor.swift`, `BuddyModuleControllers.swift`: 349 Palico/Palamute weapons (`ota_Wpn`/`otd_Wpn` pictures, 430 material rows) & 684 armor pieces (`ota_Amr`/`otd_Amr` pictures, `ResistanceShade.palicoStyle`, 784 material rows), with companion/part and rarity filters.
  - `Features/Meowcenaries/MeowcenariesReward.swift`, `MeowcenariesModuleController.swift`: 1,673 Meowcenaries rewards (`DB_ItmtoPaliTeam`, `PaliTeam_%03d` target icons) with Rank, Target Type, and Location filters plus per-target reward details.
- **Phase 10: Combinations & Awards [1 d]** ✅ done 2026-12-22
  - `Features/Combinations/Combination.swift`, `CombinationModuleController.swift`: 99 crafting recipes (`DB_ItmtoCbo`, supporting 20 single-item recipes with `ItmB_ID = -1`) with item cross-links for Result, Item A, and Item B.
  - `Features/Awards/Award.swift`, `AwardModuleController.swift`: 100 Guild Card awards (`ID_Awd_Name` + `ID_Awd_Des`, `Awd_%02d` icons) searchable by name and description.

### M4: Set Tools

- **Phase 11: Armor Set Builder (`Asb`) [2 d]** ✅ done 2026-12-22
  - `SetTools/{Talisman,TalismanStore,TalismanEditorViewController,TalismanWindowController,ArmorSet,SkillCalculator,ArmorSetSummary,ArmorSetDocument,ArmorSetPickerViewController,ArmorSetViewController,ArmorSetWindowController,ArmorSetBuilderModuleController}.swift` + `Info.plist` (`.mhrsset` `NSDocument` with autosave, Versions, and undo).
  - Pure-Swift level-based skill calculator (active/max/overcap levels), tiered decoration slots (`Lv1–4`) + weapon Rampage slot (`R1–3`), My Talisman manager with CSV import/export, 38-number Set Code import/export, defense/resistance totals, and merged crafting materials.
- **Phase 12: Armor Set Finder (`Asf`) [2 d]** ✅ done 2026-12-22
  - `SetTools/{ExclusionStore,ExclusionSheetViewController,ArmorSetFinder,ArmorSetFinderViewController,ArmorSetFinderModuleController}.swift`.
  - Pure-Swift branch-and-bound solver (`ArmorSetFinder` + `TieredDecorationSolver`) for Rise/Sunbreak tiered slots (Lv1–4) and level-based skills, Max Rank (`Low`/`High`/`Master`) & Gender filters, talisman pool & armor/decoration blacklist with undo, live preview & one-click Open in Set Builder, and state restoration hooks.

### M5: Polish

- **Phase 13: Accessibility, 9-language localization & App Icon [1 d]** ✅ done 2026-12-22
  - Translated all 264 keys in `Localizable.xcstrings` across all 9 languages (reused 92 from `MHXX Dex`, translated 27 MHRS-specific keys, removed 2 stale keys; 0 untranslated).
  - Added VoiceOver accessibility labels and tooltips for icon-only buttons and Set Finder controls (and verified `SlotLevelsView` accessibility).
  - Generated 10-size macOS `AppIcon.appiconset` (16×16 through 512×512@2x) featuring Malzeno (`Mon_B_091`) on a Sunbreak crimson-obsidian squircle.
  - Full Swift 6 (`-warnings-as-errors`) audit across `DexAppKit`, `MHDexKit`, `MHRS Dex`, `MHXX Dex`, and `Poke Dex`.

---

## 3. Milestones

| Milestone | Phases | Status |
|---|---|---|
| M0 Groundwork | G1 | ✅ Done 2026-12-22 |
| M1 Foundation | 1 | ✅ Done 2026-12-22 |
| M2 Core | 2–7 | ✅ Done 2026-12-22 |
| M3 Secondary | 8–10 | ✅ Done 2026-12-22 |
| M4 Set tools | 11–12 | ✅ Done 2026-12-22 |
| M5 Polish | 13 | ✅ Done 2026-12-22 |
