# MHR Dex Port Plan

Port of the Windows app `MHR Dex.exe` (Monster Hunter Rise) to a native **macOS** app in the Xcode project at `Xcode/`. Paths in this plan are relative to this folder (`MHR Dex/` in the repo).

- **Source:** `Windows/MHR Dex.exe`, a 32-bit WinForms app obfuscated with Dotfuscator, reading SQLite through System.Data.SQLite.
- **Target:** `Xcode/MHR Dex.xcodeproj`, macOS only, minimum **macOS 26 Tahoe**. Swift 6 language mode with `nonisolated` default isolation and upcoming features (`NonisolatedNonsendingByDefault`, `InferIsolatedConformances`, `MemberImportVisibility`), matching `Packages/DexKit` and `MHRS Dex`.
- **Shared packages:** `Packages/DexKit` (`DexAppKit` + `MHDexKit`, including `SlotLevels` / `SlotLevelsView`).

---

## 1. Evidence summary (static analysis of `Windows/`)

| Fact | Evidence |
|---|---|
| Database is disguised & RC4-encrypted | `System.Data.SQLite.Linq.dll` (2.99 MB, 2,928 pages × 1,024 bytes). Password across three int32 FieldRVA arrays in `.sdata` (`0x4fe600/30/60`): `Steal_My_Stuff_Then_Make_$Money??`. System.Data.SQLite legacy RC4 codec. |
| Schema | **66 tables** (MHRS Dex's 69 tables minus Sunbreak's 3 Rampage Decoration tables: `DB_RampDco`, `DB_ItmtoRampDco`, `ID_RampDco_Name`), 9 language columns (`_0`…`_8`), **0 empty language columns**. |
| Schema diffs vs `MHRS Dex` | `DB_Itm` has no `Type` column; `DB_Amr` has no `Rank` column (`Rare <= 3` Low / `Rare >= 4` High); `DB_Wpn` has no `SlotR` column; `ID_Awd_Name` & `ID_Awd_Des` name their primary key `Amr_ID` instead of `Awd_ID`. |
| UI strings | `Windows/Language/Language.*.resources`: **245 keys × 9 languages**. |
| Game icons | `MHR_Dex.Resource Image.resources` + `o.resources` (18 `Module_*` icons): **1,614 images**. |
| Equipment pictures | `System.Data.SQLite.EF6.dll` (3.70 MB, assembly `Image_MHR_ImgFile`): **981 pictures (3.4 MB)** across `WpnImg` (610), `AmrImgM` (80), `AmrImgF` (80), `PaliWpnImg` (107), `PaliAmrImg` (104). |
| Weapon upgrade tree | Hard-coded in MethodDef `0x06000864` (67,514 bytes) starting at `IL_002C` (**1,293 parents, 1,628 upgrade links**, **0 mismatches** vs `DB_Wpn.Child` across all 1,860 weapons). |
| 17 active modules | `Itm`, `Wpn`, `Amr`, `Mon`, `Qst`, `Skl`, `Loc`, `Dco`, `RampSkl`, `PaliWpn`, `PaliAmr`, `PaliTeam`, `HHSong`, `Cbo`, `Asb`, `Asf`, `Awd` (`KtchSkl` button icon in `o.resources` has no backing table or string key). |

---

## 2. Phases

### M0: Groundwork

- **G1: Data, strings, images, and weapon tree** ✅ done 2026-12-24
  - `Tools/decrypt_db.py` → `Xcode/MHR Dex/Resources/mhr.sqlite` (2,928 pages, `integrity_check: ok`).
  - `Tools/dump_schema.py` → `Tools/schema.md` (66 tables, 0 empty language columns).
  - `Tools/extract_strings.py` → `Xcode/MHR Dex/Resources/Dex.xcstrings` (245 keys × 9 languages).
  - `Tools/extract_images.py` → `GameImages.xcassets` (1,614 icons) and `EquipmentImages.xcassets` (981 pictures, 3.4 MB).
  - `Tools/extract_weapon_tree.py` → `Xcode/MHR Dex/Resources/WeaponTree.json` (1,293 parents, 1,628 upgrade links, 0 mismatches).

### M1: Foundation

- **Phase 1: Scaffold `MHR Dex.xcodeproj` & App shell** ✅ done 2026-12-24
  - `Xcode/MHR Dex.xcodeproj` (`project.xcproj` + shared scheme), `Info.plist` (`.mhrset`), `MHRDexApp.swift` (`MHRSettings` Handicraft 0–5), `Module.swift` (17 modules), `Assets.xcassets`, and initial `Localizable.xcstrings`.

### M2: Core Modules

- **Phase 2: Items (list & detail)** ✅ done 2026-12-24
  - `DB_Itm` (985 valid items, rarity `1–7`, no `Type` column) and 12 cross-link detail sections (excluding Rampage decorations).
- **Phase 3: Monsters (hitzones & drops)** ✅ done 2026-12-24
  - `ID_Mon_Name` (72 monsters), `DB_Mon_Weak`, Low/High `DB_ItmtoMon` drops, and `DB_Qst` appearances.
- **Phase 4: Weapons (tree, list, filters, detail)** ✅ done 2026-12-24
  - `DB_Wpn` (1,860 weapons, rarity `1–7`, tiered `Slot1..3`, no `SlotR`), `WeaponTree.json`, Handicraft `+0…+5`, Rampage skills, Horn melodies, bowgun ammo, bow coatings.
- **Phase 5: Armor (list, filters, detail)** ✅ done 2026-12-24
  - `DB_Amr` (668 valid pieces, rarity `1–7`, Low/High derived from rarity), tiered slots, `ResistanceShade`, `Series`-grouped set totals.
- **Phase 6: Skills, Decorations & Rampage Skills** ✅ done 2026-12-24
  - `DB_Skl` (362 skill levels), `DB_Dco` (101 valid decorations, Lv1–3), and `DB_RampSkl` (246 valid Rampage skills).
- **Phase 7: Quests (list, filters, detail)** ✅ done 2026-12-24
  - `DB_Qst` (246 quests), category/rank/location/monster filters, monster icons, and `DB_ItmtoQst` rewards.

### M3: Secondary Modules

- **Phase 8: Locations & Horn Melodies** ✅ done 2026-12-24
  - `ID_Loc_Name` (9 locations, Low/High gathering, inline `⌥⌘F` item filter) and `DB_HHSong` (26 melodies).
- **Phase 9: Buddy Gear & Meowcenaries** ✅ done 2026-12-24
  - `DB_PaliWpn` (196 valid), `DB_PaliAmr` (380 valid), and `DB_ItmtoPaliTeam` (935, Low/High).
- **Phase 10: Combinations & Awards (single-pane)** ✅ done 2026-12-24
  - `DB_ItmtoCbo` (99 recipes with `bindLinks`) and `ID_Awd_Name`/`ID_Awd_Des` (50 awards, `Amr_ID` key, full-width single-pane table).

### M4: Set Tools

- **Phase 11: Armor Set Builder (`Asb`)** ✅ done 2026-12-24
  - `.mhrset` `NSDocument`, level-based `SkillCalculator`, tiered `Slot1..3` (no `SlotR`), `TalismanStore` (`1…7` rarity, `0…3` slots), 38-number Set Code import/export, defense/resistance totals, crafting materials.
- **Phase 12: Armor Set Finder (`Asf`)** ✅ done 2026-12-24
  - Branch-and-bound solver for Rise tiered slots (`Lv1–3`) & level-based skills, Low/High max rank (`Rare <= 3` / `Rare >= 4`) & gender filters, talisman pool & blacklist, Open in Set Builder.

### M5: Polish

- **Phase 13: 9-language localization, accessibility & App Icon** ✅ done 2026-12-24
  - Complete 9-language `Localizable.xcstrings` (246 keys × 9 languages, 0 missing), fixed 3 `Rank` localization table lookups, 10-size macOS `AppIcon.appiconset` extracted from `MHR Dex.exe`, and final Swift 6 `-warnings-as-errors` audit (`EXIT=0`).
