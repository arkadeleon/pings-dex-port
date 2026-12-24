# MHX Dex Port Plan

Port of the Windows app `MHX Dex.exe` (v1.1 Build 7, 2017-01-06) to a native **macOS** app in the Xcode project at `Xcode/`. Paths in this plan are relative to this folder (`MHX Dex/` in the repo).

- **Source:** `Windows/MHX Dex.exe`, a 32-bit WinForms app obfuscated with Dotfuscator, reading SQLite through System.Data.SQLite.
- **Target:** `Xcode/MHX Dex.xcodeproj`, macOS only, minimum **macOS 26 Tahoe**. Swift 6 language mode with `nonisolated` default isolation and upcoming features (`NonisolatedNonsendingByDefault`, `InferIsolatedConformances`, `MemberImportVisibility`), matching `Packages/DexKit` and the other ported Dex apps.
- **Shared packages:** `Packages/DexKit` (`DexAppKit` + `MHDexKit`, including classic Set Tools: `ArmorSetBuilderModuleController`, `ArmorSetFinderModuleController`, `TalismanWindowController`, and `ArmorSetDocumentController`).

---

## 1. Evidence summary (static analysis of `Windows/`)

| Fact | Evidence |
|---|---|
| Database is disguised & RC4-encrypted | `System.Data.SQLite.Linq.dll` (7.69 MB, 7,507 pages × 1,024 bytes). Password stored across three int32 FieldRVA arrays at `0x6e0000`, `0x6e0028`, and `0x6e0050`: `dAtA_tHEIFs_fAMilY_aLl_dIE!!!`. System.Data.SQLite legacy RC4 codec. |
| Schema | **84 tables** (identical table set to `MHXX Dex`; only 1 column diff: `DB_CompSkl` has no `ID` column), 9 language columns (`_0`…`_8`), **0 empty language columns**. |
| UI strings | `Windows/Language/Language.*.resources`: **232 keys × 9 languages** (identical key set to `MHXX Dex`). |
| Game icons | `MHX_Dex.Resource Image.resources` + `l.resources` (21 `Module_*` icons) + `v.resources` (`PeliTeam_000`): **2,603 images**. |
| Equipment pictures | `System.Data.SQLite.EF6.dll` (80.7 MB, assembly `Image_MHX_ImgFile`): **2,880 pictures (79.7 MB)** across `WpnImg` (1,240), `AmrImgF` (663), `AmrImgM` (653), `PeliAmrImg` (152), `PeliWpnImg` (147), `KinsectImg` (25). |
| Weapon upgrade tree | Hard-coded in MethodDef `0x06000c17` (232,259 bytes) filling `TreeNode[]` indexed by `Wpn_ID`, starting at `IL_0025` after a 37-byte Dotfuscator prologue (**4,910 parents, 5,586 upgrade links**). |
| Kinsect upgrade tree | Hard-coded in MethodDef `0x06000138` (3,490 bytes) filling `TreeNode[]` indexed by `ISKinsect_ID`, starting at `IL_0025` (**72 parents, 92 upgrade links**). |
| 21 modules | `Mon`, `Qst`, `Ara`, `Hfh`, `Loc`, `Awd`, `Wpn`, `Amr`, `Skl`, `Jew`, `HHSong`, `ISKinsect`, `BGAmmo`, `Itm`, `Cbo`, `Vet`, `PeliWpn`, `PeliAmr`, `PeliTeam`, `Asb`, `Asf` (identical 21-module set to `MHXX Dex`). |

---

## 2. Phases

### M0: Groundwork

- **G1: Data, strings, images, weapon tree, and kinsect tree** ✅ done 2026-12-24
  - `Tools/decrypt_db.py` → `Xcode/MHX Dex/Resources/mhx.sqlite` (7,507 pages).
  - `Tools/dump_schema.py` → `Tools/schema.md` (84 tables, 0 empty language columns).
  - `Tools/extract_strings.py` → `Xcode/MHX Dex/Resources/Dex.xcstrings` (232 keys × 9 languages).
  - `Tools/extract_images.py` → `GameImages.xcassets` (2,603 icons) and `EquipmentImages.xcassets` (2,880 pictures, 79.7 MB).
  - `Tools/extract_weapon_tree.py` → `Xcode/MHX Dex/Resources/WeaponTree.json` (4,910 parents, 5,586 upgrade links).
  - `Tools/extract_kinsect_tree.py` → `Xcode/MHX Dex/Resources/KinsectTree.json` (72 parents, 92 upgrade links).

### M1: Foundation & Set Tools

- **Phase 1: Scaffold `MHX Dex.xcodeproj`, App shell & MHDexKit Set Tools** ✅ done 2026-12-24
  - `Xcode/MHX Dex.xcodeproj` (`project.xcproj` + shared scheme), `Info.plist` (`.mhxset` document type), `MHXDexApp.swift` (`MHXSettings` with Handicraft 0–2, wired to `MHDexKit` Set Tools with `MHSkillRules(torsoUpTreeID: 1)`), `Module.swift` (21 modules conforming to `DexAppModule`), `Assets.xcassets`, and initial `Localizable.xcstrings`.

### M2: Core Modules

- **Phase 2: Items (list & detail)** ✅ done 2026-12-24
  - `DB_Itm` (1,856 listed items `Itm_ID <= 1856` + 41 internal bowgun ammo `1857–1897`, rarity `1–7`), 16 cross-link detail sections with `Mon_S_%03d` and `Itm_%04d` icons.
- **Phase 3: Monsters (hitzones, ailments, traps & drops)** ✅ done 2026-12-24
  - `ID_Mon_Name` (105 listed monsters `1…105`, `Mon_S_%03d`/`Mon_B_%03d`/`MonPart_%03d`), MHX trap item IDs (`70/83/82/71`), `DB_Mon_Weak` (695), `DB_Mon_Ail` (840), `DB_Mon_Trap` (525), and `DB_ItmtoMon` drops across Low/High/Deviant ranks (`1–2, 4–9`).
- **Phase 4: Weapons (tree, list, filters, detail)** ✅ done 2026-12-24
  - `DB_Wpn` (6,156 weapons, rarity `1–8`), `WeaponTree.json` (4,910 parents / 5,586 links), Handicraft `+0/+1/+2` sharpness via `MHXSettings`, bowgun ammo filter (`Itm_ID 98–129`), gunner/bow tables, Horn melodies, and `WpnImg` (1,240 pictures).
- **Phase 5: Armor (list, filters, detail)** ✅ done 2026-12-24
  - `DB_Amr` (3,181 pieces, rarity `1–8`), part/class/gender/rarity/slot/skill-tree A&B filters, same-set piece totals, and `AmrImgM`/`AmrImgF` (0 missing).
- **Phase 6: Skills & Decorations** ✅ done 2026-12-24
  - `DB_Skl` (269 skills across 148 active trees) with Decoration/Armor cross-links, and `DB_Jew` (252 decoration recipes, 33 dual-recipe) with slot filter and material links.
- **Phase 7: Quests (list, filters, detail)** ✅ done 2026-12-24
  - `DB_Qst` (726 quests across 9 MHX `ID_Qst_Lv` groups `1–9`, `lastSmallMonsterID = 34`, locations `1–21` with day/night `22–29`) and 19,093 reward rows across lines A–D.

### M3: Secondary Modules

- **Phase 8: Locations & Arena Quests** ✅ done 2026-12-24
  - `ID_Loc_Name` (21 listed locations `1–21` with `Loc_01–21` maps, Low/High gathering ranks `1–2`, 4,545 gathering rows, inline `⌥⌘F` item filter) and `DB_Ara` (30 arena quests, 5 fixed gear sets A–E for hunter/Palico).
- **Phase 9: Horn Melodies, Kinsects & Bowgun Ammo** ✅ done 2026-12-24
  - `DB_HHSong` (75 melodies with note & category filters), `DB_ISKinsect` (97 kinsects + `KinsectTree.json` + 25/25 `KinsectImg`), and `DB_BGAmmo` (762 bowguns with MHX ammo item IDs `98–129` & `1857–1897`).
- **Phase 10: Palico Gear, Meownster Hunters, Hunters for Hire, Veggie Elder, Combinations & Awards** ✅ done 2026-12-24
  - `DB_PeliWpn` (284, rarity `1–8`), `DB_PeliAmr` (557, rarity `1–8`, 299/299 Palico pictures), `DB_ItmtoPeliTeam` (753, Low/High ranks `1–2`, 6 zones), `DB_Hfh` (132, Low/High Hub levels `16–22`), `DB_ItmtoVet` (359), `DB_ItmtoCbo` (161), and `ID_Awd_Name` (100 awards, `Awd_001–100`). All 21 modules wired in `MHXDexApp.swift`.

### M4: Polish

- **Phase 11: 9-language localization, accessibility & App Icon** ✅ done 2026-12-24
  - Completed 9-language `Localizable.xcstrings` (168 keys × 9 languages, 0 incomplete), audited accessibility labels across all controls and icon-only columns (0 missing), extracted the 256×256 PE icon from `Windows/MHX Dex.exe` into the 10-size macOS `AppIcon.appiconset`, and passed Swift 6 `-warnings-as-errors` typecheck.
