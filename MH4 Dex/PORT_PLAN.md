# MH4 Dex Port Plan

Port of the Windows app `MH4 Dex.exe` (v1.0 Build 4, 2016-10-07) to a native **macOS** app in the Xcode project at `Xcode/`. Paths in this plan are relative to this folder (`MH4 Dex/` in the repo).

- **Source:** `Windows/MH4 Dex.exe`, a 32-bit WinForms app obfuscated with Dotfuscator, reading SQLite through System.Data.SQLite.
- **Target:** `Xcode/MH4 Dex.xcodeproj`, macOS only, minimum **macOS 26 Tahoe**. Swift 6 language mode with `nonisolated` default isolation and upcoming features (`NonisolatedNonsendingByDefault`, `InferIsolatedConformances`, `MemberImportVisibility`), matching `Packages/DexKit` and the other ported Dex apps.
- **Shared packages:** `Packages/DexKit` (`DexAppKit` + `MHDexKit`, including classic Set Tools: `ArmorSetBuilderModuleController`, `ArmorSetFinderModuleController`, `TalismanWindowController`, and `ArmorSetDocumentController`).

---

## 1. Evidence summary (static analysis of `Windows/`)

| Fact | Evidence |
|---|---|
| Database is disguised & RC4-encrypted | `System.Data.SQLite.Linq.dll` (2.93 MB, 2,864 pages × 1,024 bytes). Password stored across two int32 FieldRVA arrays at `0x5afa00` and `0x5afa40`: `m0TheRfuCKeRdIEn0W!`. System.Data.SQLite legacy RC4 codec. |
| Schema | **79 tables** (identical to MH4G's 80 tables minus `DB_ItmtoGid`, `DB_Qst.Mon8_ID`, and `DB_ItmtoQst.Region`), 9 language columns (`_0`…`_8`), **0 empty language columns**. |
| UI strings | `Windows/Language/Language.*.resources`: **232 keys × 9 languages** (identical key set to `MH4G Dex`). |
| Game icons | `MH4_Dex.Resource Image.resources` + launcher `i.resources`: **1,870 images** (20 `Module_*` icons). |
| Equipment pictures | `System.Data.SQLite.EF6.dll` (32.0 MB, assembly `Image_MH4_ImgFile`): **1,495 pictures (31.5 MB)** across `WpnImg` (617), `AmrImgM` (363), `AmrImgF` (365), `FelyWpnImg` (77), `FelyAmrImg` (73). |
| Weapon upgrade tree | Hard-coded in MethodDef `0x0600088a` (42,204 bytes) filling `TreeNode[]` indexed by `Wpn_ID`, starting at `IL_0025` after a Dotfuscator prologue (**813 parents, 985 upgrade links**). |
| 20 modules | `Mon`, `Wpn`, `Amr`, `Skl`, `Jew`, `Itm`, `Qst`, `Loc`, `Ara`, `HHSong`, `FelyWpn`, `FelyAmr`, `FelyTeam`, `Hfh`, `Wwt`, `Vet`, `Cbo`, `Awd`, `Asb`, `Asf` (all 21 of `MH4G Dex` except `Gid` / Guild Quests). |

---

## 2. Phases

### M0: Groundwork

- **G1: Data, strings, images, and weapon tree** ✅ done 2026-12-23
  - `Tools/decrypt_db.py` → `Xcode/MH4 Dex/Resources/mh4.sqlite` (2,864 pages).
  - `Tools/dump_schema.py` → `Tools/schema.md` (79 tables, 0 empty language columns).
  - `Tools/extract_strings.py` → `Xcode/MH4 Dex/Resources/Dex.xcstrings` (232 keys × 9 languages).
  - `Tools/extract_images.py` → `GameImages.xcassets` (1,870 icons) and `EquipmentImages.xcassets` (1,495 pictures, 31.5 MB).
  - `Tools/extract_weapon_tree.py` → `Xcode/MH4 Dex/Resources/WeaponTree.json` (813 parents, 985 upgrade links).

### M1: Foundation & Set Tools

- **Phase 1: Scaffold `MH4 Dex.xcodeproj`, App shell & MHDexKit Set Tools** ✅ done 2026-12-23
  - `Xcode/MH4 Dex.xcodeproj` (`project.xcproj` + shared scheme), `Info.plist` (`.mh4set` document type), `MH4DexApp.swift` (wired to `MHDexKit` Set Tools: `Asb`, `Asf`, `MyTalisman`), `Module.swift` (20 modules conforming to `DexAppModule`), `Assets.xcassets`, and initial `Localizable.xcstrings`.

### M2: Core Modules

- **Phase 2: Items (list & detail)** ✅ done 2026-12-23
  - `DB_Itm` (1,223 items), rarity `1–7`, 17 cross-link detail sections (same as MH4G minus Guild Quests; `Mon_S_%02d` two-digit icons).
- **Phase 3: Monsters (hitzones, ailments, traps & drops)** ✅ done 2026-12-23
  - `ID_Mon_Name` (72 listed monsters `1…72`, plus `73 Unstable`, `74 Frenzy`), two-digit icons (`Mon_S_%02d`/`Mon_B_%02d`/`MonPart_%02d`), MH4 trap item IDs (`62/73/74/63`), Low/High drops (`Rank_ID` 1–2), hitzones (509), ailments (504), traps (360), and 7-slot quest appearances (`Mon1_ID…Mon7_ID`).
- **Phase 4: Weapons (tree, list, filters, detail)** ✅ done 2026-12-23
  - `DB_Wpn` (1,202 weapons, rarity `1–7`, 14 weapon types), `DB_Wpn_Gun` (5,942 rows), `DB_ItmtoWpn` (4,666 rows), `DB_HHSongtoWpn` (444 rows), `WeaponTree.json` (813 parents, 985 links), Sharpness + Handicraft `+0/+1`, and `WpnImg` (617 pictures).
- **Phase 5: Armor (list, filters, detail)** ✅ done 2026-12-23
  - `DB_Amr` (1,799 pieces, rarity `1–7`, parts `1–5`), `DB_SklTreetoAmr` (6,267 rows), `DB_ItmtoAmr` (6,709 rows), `AmrImgM` (363) / `AmrImgF` (365), skill tree filters A/B, and same-set piece totals.
- **Phase 6: Skills & Decorations** ✅ done 2026-12-23
  - `DB_Skl` (259 skills across 129 skill trees), `DB_CompSkl` (35 compound skill relations), `DB_Jew` (266 decoration recipes, 34 duplicate-recipe items, 48 relic-only `Price <= 0`), `DB_SklTreetoJew` (433 rows), and `DB_ItmtoJew` (575 rows).
- **Phase 7: Quests (list, filters, detail)** ✅ done 2026-12-23
  - `DB_Qst` (312 quests, 7 monster slots `Mon1_ID…Mon4_ID` targets + `Mon5_ID…Mon7_ID` intruders, `Mon_S_%02d` two-digit icons, `lastSmallMonsterID = 20`, `Qst_Lv_ID` 12–17 / 21–27 / 29–35, `Loc_ID` 1–15) and `DB_ItmtoQst` (6,925 rows, reward lines A–C without `Region`).

### M3: Secondary Modules

- **Phase 8: Locations & Arena Quests** ✅ done 2026-12-23
  - `ID_Loc_Name` (15 hunting/quest locations `1…15`, `Loc_01…15` maps, Low/High `Rank_ID` 1–2, `DB_ItmtoLoc` 2,408 rows, `⌥⌘F` inline gathering filter) and `DB_Ara` (20 arena quests, `DB_Ara_Wpn` 100 / `DB_Ara_Amr` 500 / `DB_Ara_Itm` 126 / `DB_Ara_ItmBox` 1,192, `Mon_S_%02d` icons, 5 fixed gear sets A–E).
- **Phase 9: Horn Melodies, Palico Gear & Meownster Hunters** ✅ done 2026-12-23
  - `DB_HHSong` (75 melodies, note & category filters, weapon cross-links), `DB_FelyWpn` (77 weapons, `FelyWpnImg`), `DB_FelyAmr` (143 pieces, `FelyAmrImg`), and `DB_FelyTeam` (30 routes, `Rank_ID` 1, `Mon_S_%02d` icons, 82 reward rows).
- **Phase 10: Hunters for Hire, Wyporium Trade, Veggie Elder, Combinations & Awards** ✅ done 2026-12-23
  - `DB_Hfh` (78 quests, `Lv_ID` 21–27, `Mon_S_%02d`, 1,440 rewards), `DB_ItmtoWwt` (63 trades), `DB_ItmtoVet` (237 trades), `DB_ItmtoCbo` (152 combinations), and `ID_Awd_Name` (120 awards, `Awd_001…120`). All 20 MH4 modules are now wired in `MH4DexApp.swift`.

### M4: Polish

- **Phase 11: 9-language localization, accessibility & App Icon** ✅ done 2026-12-23
  - Completed 9-language `Localizable.xcstrings` (`de`, `en`, `es`, `fr`, `it`, `ja`, `ko`, `zh-Hans`, `zh-Hant`; 158 keys, 100% translated), audited accessibility across all interactive controls, extracted the 256×256 RGBA Gore Magala icon from `Windows/MH4 Dex.exe` into the 10-size macOS `AppIcon.appiconset`, and passed final Swift 6 `-warnings-as-errors` typecheck across all 52 Swift files.
