# MH3G Dex — macOS Port Plan

Native macOS (AppKit, Swift 6, macOS 26.0+) port of Ping’s MH3G Dex v1.0 Build 9, built on `DexAppKit` and `MHDexKit`.

## Data Extraction Summary (M0 — Completed)

- **Database** (`mh3g.sqlite`): 11.4 MB (11,177 pages × 1,024 bytes), 77 tables, 9 languages (`en`, `zh-Hans`, `zh-Hant`, `ja`, `ko`, `de`, `fr`, `it`, `es`), **0 empty language columns**.
  - Password extracted from `.sdata` (`0xa38400`, `0xa38440`) in `MH3G Dex.exe`.
  - All 10 classic `SetTools` tables are directly compatible with `MHDexKit` (`Torso Up` = `SklTree_ID 1`, 0 zero-price jewels).
  - `DB_Wpn.Child` is a self-contained pre-order tree encoding for all 12 weapon types (1,421 weapons total); no external `weapon_tree.json` is needed.
- **Strings** (`Dex.xcstrings`): 232 keys × 9 languages from `Windows/Language/Language.*.resources`.
- **Images**:
  - `GameImages.xcassets`: 1,807 images (21 module buttons, 1,343 items, 157 monsters, 120 weapons, 60 armor, 49 monster parts, 14 locations, 9 flags, 8 HH notes, 11 stats, 7 quests, 8 misc).
  - `EquipmentImages.xcassets`: 828 pictures (23.1 MB: `AmrImg` 208, `WpnImg` 620).

## 21 Modules

| Section | Code | Module | Tables |
| --- | --- | --- | --- |
| Hunting | `Mon` | Monster | `ID_Mon_Name`, `DB_Mon_Weak`, `DB_Mon_Ail`, `DB_Mon_Trap`, `DB_ItmtoMon`, `DB_Qst`, `DB_Ara` |
| Hunting | `Qst` | Quest | `DB_Qst`, `ID_Qst_*`, `DB_ItmtoQst` |
| Hunting | `Ara` | Arena Quest | `DB_Ara`, `ID_Ara_Name`, `DB_AratoWpn`, `DB_AratoAmr`, `DB_AratoItmBox`, `DB_ItmtoAra` |
| Hunting | `Hfh` | Hunters for Hire | `DB_Hfh`, `ID_Hfh_Name`, `DB_ItmtoHfh` |
| Hunting | `Loc` | Location | `ID_Loc_Name`, `DB_ItmtoLoc`, `ID_Loc_Ara`, `ID_Loc_GetType`, `DB_Qst`, `DB_ItmtoVet` |
| Hunting | `Awd` | Award | `ID_Awd_Name`, `ID_Awd_Des`, `ID_Awd_HowToGet` |
| Equipment | `Wpn` | Weapon | `DB_Wpn` (12 types, `Child` tree), `ID_Wpn_*`, `DB_Wpn_Gun`, `DB_ItmtoWpn`, `DB_HHSongtoWpn` |
| Equipment | `Amr` | Armor | `DB_Amr`, `ID_Amr_Name`, `DB_SklTreetoAmr`, `DB_ItmtoAmr` |
| Equipment | `Skl` | Skill | `DB_Skl`, `ID_SklTree_Name`, `ID_Skl_Name`, `ID_Skl_Des`, `DB_CompSkl`, `DB_SklTreetoAmr`, `DB_SklTreetoJew` |
| Equipment | `Jew` | Decoration | `DB_Jew`, `DB_SklTreetoJew`, `DB_ItmtoJew` |
| Equipment | `HHSong` | Horn Melody | `DB_HHSong`, `DB_HHSongtoWpn`, `ID_Wpn_HHSongCategory`, `ID_Wpn_RecitalEffect` |
| Items | `Itm` | Item | `DB_Itm`, `ID_Itm_Name`, plus reverse links across all 12 item-referencing tables |
| Items | `Cbo` | Combo | `DB_ItmtoCbo`, `DB_ItmtoCboU` |
| Items | `Act` | Argosy Captain | `DB_ItmtoAct`, `ID_Act_Loc` |
| Items | `Flt` | Hunting Fleet | `DB_ItmtoFlt`, `ID_Flt_Name` |
| Items | `VlgRqst` | Villager Request | `DB_VlgRqst`, `ID_VlgRqst_Name`, `ID_VlgRqst_Reward`, `DB_ItmtoVlgRqst` |
| Items | `Vet` | Veggie Elder | `DB_ItmtoVet` |
| Charms | `Tls` | Talisman | `DB_Tls` (261,448 rows), `ID_Tls_Lv`, `DB_Rnd` |
| Charms | `RndTbl` | Rnd Table (T) | `DB_Rnd` (65,362 rows), `DB_Tls` |
| Set Tools | `Asb` | Armor Set Builder | `MHDexKit` (`ArmorSetBuilderModuleController`, `.mh3gset`) |
| Set Tools | `Asf` | Armor Set Finder | `MHDexKit` (`ArmorSetFinderModuleController`, `TalismanWindowController`, `ExclusionStore`) |

## Phased Plan

- [x] **M0 — Data Extraction & Analysis**: `Tools/` scripts, `mh3g.sqlite`, `schema.md`, `Dex.xcstrings`, `GameImages.xcassets`, `EquipmentImages.xcassets`.
- [x] **Phase 1 — App Shell & MHDexKit SetTools**: Xcode project, `MH3GDexApp`, `Module`, `Info.plist` (`.mh3gset`), live `ArmorSetBuilder` + `ArmorSetFinder` + `MyTalisman` via `MHDexKit`.
- [x] **Phase 2 — Monster (`Mon`)**: List, hitzones (`DB_Mon_Weak`), ailments (`DB_Mon_Ail`), traps (`DB_Mon_Trap`), rewards (`DB_ItmtoMon`), quests, arena quests.
- [x] **Phase 3 — Quest (`Qst`) & Location (`Loc`)**: Quest list/filters/detail (monsters, rewards by region/type) and Location list/detail (gathering by rank/area/method, quests, Veggie Elder).
- [x] **Phase 4 — Skill (`Skl`) & Decoration (`Jew`)**: Skill tree list/detail (tiers, compound skills `DB_CompSkl`, armor, decorations) and Decoration list/filters/detail.
- [x] **Phase 5 — Armor (`Amr`)**: Armor list + gallery, wearer/part/rarity/slots/skill filters, detail (stats, skills, materials, equipment image).
- [ ] **Phase 6 — Weapon (`Wpn`) & Horn Melody (`HHSong`)**: 12-type weapon tree (`DB_Wpn.Child`), gallery, search/filters, detail (sharpness +1 toggle, bowgun ammo `DB_Wpn_Gun`, bow shots, GL shelling, SA phial, HH melodies, upgrade path, materials) and Horn Melody module.
- [ ] **Phase 7 — Item (`Itm`)**: Item list/filters/detail with full reverse lookups across monsters, quests, arena, locations, weapons, armor, decorations, combos, Argosy Captain, Hunting Fleet, Hunters for Hire, Villager Requests, and Veggie Elder.
- [ ] **Phase 8 — Arena Quest (`Ara`) & Hunters for Hire (`Hfh`)**: Arena quests (target times, rewards, 5 preset loadouts with weapons/armor/item pouch) and Hunters for Hire (rank/location filters, rewards).
- [ ] **Phase 9 — Village & Trade (`Act`, `Flt`, `VlgRqst`, `Vet`, `Cbo`, `Awd`)**: Argosy Captain, Hunting Fleet, Villager Requests, Veggie Elder, Combination List, and Awards.
- [ ] **Phase 10 — Charm Tables (`Tls` & `RndTbl`)**: High-volume Talisman search (`DB_Tls`, 261k rows with SQL filtering & table filter) and Rnd Table / Charm Table lookup (`DB_Rnd`, 65k rows).
- [ ] **Phase 11 — Localization, Accessibility & App Icon**: 9-language `Localizable.xcstrings`, VoiceOver labels, macOS AppIcon.
