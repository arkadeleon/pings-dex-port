# Armor Set Finder Notes (`Form_Dex_Asf` / `winbind.dll`)

Static reverse-engineering notes for Phase 24 (`Form_Dex_Asf` class `r`, `Form_Dex_Asf_Excl` class `p`, and `Windows/winbind.dll`). No Windows binaries were executed.

## 1. Original Architecture

- `Windows/winbind.dll` is a native 32-bit x86 MSVC build of BreakDS's open-source C++ engine **Monster Avengers** (`E:\projects\monster-avengers\cpp\winbind\Release\winbind.pdb`).
- It exports only two C symbols:
  - `Initialize` (`@ 0x11ca0`)
  - `DoSearch` (`@ 0x11d90`)
- Internal C++ pipeline (from RTTI in `winbind.dll`):
  - `ArmorUp` (`core/armor_up.h`) — core search engine
  - `SkillSplitPruner` — prunes partial armor combinations by achievable skill points
  - `DefensePruner` — prioritizes and prunes by defense
  - `JewelPruner` (`utils/jewels_query.h`) — checks whether remaining slots can socket decorations to meet deficits
  - `Unpacker` → `Finalizer` → `DexFormatter` (`utils/formatter.h`) — expands equivalence groups into concrete sets and formats them as Ping's Dex 31-integer `ASBCode` rows.

## 2. Data Fed to `Initialize` (`Tools/sql/u1704.sql`, lines 270–276)

1. **Skill thresholds (`DB_Skl`)**:
   ```sql
   SELECT ID_SklTree_Name.SklTree_ID AS system_id, Pt AS points
   FROM ID_SklTree_Name
   INNER JOIN DB_Skl ON ID_SklTree_Name.SklTree_ID = DB_Skl.SklTree_ID
   WHERE system_id >= 0
   ORDER BY system_id, points
   ```
2. **Decorations (`DB_Jew`, deduplicated per `Itm_ID`)**:
   ```sql
   SELECT Jew_ID AS jewel_id, DB_Jew.Itm_ID, Slot AS slots,
          SklTree1_ID AS system_id_a, SklTree1_Pt AS points_a,
          SklTree2_ID AS system_id_b, SklTree2_Pt AS points_b
   FROM DB_Jew
   INNER JOIN ID_Itm_Name ON ID_Itm_Name.Itm_ID = DB_Jew.Itm_ID
   GROUP BY DB_Jew.Itm_ID
   ORDER BY jewel_id
   ```
   Decorations with two crafting recipes share the same `Itm_ID` and identical skills/slots, so only one `Jew_ID` per `Itm_ID` is searched.
3. **Armor (`DB_Amr` + `DB_SklTreetoAmr`)**:
   ```sql
   SELECT DB_Amr.Amr_ID AS armor_id, Part AS part, Slot AS slots, Rare AS rare,
          BorG AS weapon_type, MorF AS gender, Def AS min_defense, MaxDef AS max_defense,
          Res_Fire AS fire, Res_Thunder AS thunder, Res_Dragon AS dragon,
          Res_Water AS water, Res_Ice AS ice,
          SklTree_ID AS system_id, Pt AS points
   FROM DB_Amr
   INNER JOIN ID_Amr_Name ON ID_Amr_Name.Amr_ID = DB_Amr.Amr_ID
   INNER JOIN DB_SklTreetoAmr ON DB_SklTreetoAmr.Amr_ID = DB_Amr.Amr_ID
   WHERE armor_id > 0
   ORDER BY armor_id
   ```

## 3. Query Parameters (`Form_Dex_Asf` → `DoSearch`)

`Form_Dex_Asf` (class `r`) builds a Lisp S-expression query (`lisp/parser.h`):
- `(:max-results 100)`
- `(:gender "male")` / `(:gender "female")`
- `(:weapon-type "melee")` / `(:weapon-type "range")`
- `(:weapon-slots <0..3>)`
- `(:blacklist (<Amr_ID>...))` — from `Form_Dex_Asf_Excl` (`ArmorExclude`)
- `(:ban-jewels (<Jew_ID>...))` — from `Form_Dex_Asf_Excl` (`JewelExclude`)
- `(:amulet ...)` — talismans from `MyTalisman.csv`
- `(:skill <SklTree_ID> <Pt>)` — positive skills (`DB_Skl WHERE Pt >= 10`)
- `(:avoid-negative T)` — optional checkbox `_CheckBox_NoNegativeSkill`

## 4. Pure-Swift Engine Design (`SetTools/ArmorSetFinder.swift`)

1. **Dataset (`ArmorSetFinderDataset`)**: Loads all armor pieces (`Amr_ID > 0`), deduplicated decorations (`GROUP BY Itm_ID`), and negative skill thresholds (`DB_Skl WHERE Pt <= -10`) once from `Database`.
2. **MHXX Special Mechanics**:
   - **Torso Up (`SklTree_ID = 1`)**: Multiplies chest armor points *and* chest-socketed decoration points by `(torsoUpCount + 1)` for all non-Torso-Up trees.
   - **Secret Arts (`SklTree_ID = 204`, Skill +2)**: When `total >= 10`, adds `+2` to every non-Torso-Up skill tree present on the set.
   - **Talisman Boost (`SklTree_ID = 205`, Double Talisman)**: When `total + (hasSecretArts ? 2 : 0) >= 10`, doubles talisman points *and* talisman-socketed decoration points.
3. **Equivalence Grouping & Dominance Pruning**:
   - Each armor part is filtered by class (`BorG`), gender (`MorF`), `excludedArmorIDs`, and optional `maxRarity`.
   - Pieces are grouped into equivalence classes by `(targetSkillPoints, secretArtsPoints, talismanBoostPoints, isTorsoUp, slots)`, with concrete pieces inside each class sorted by `maxDefense` descending. All pieces with zero relevant skill points collapse into at most 4 slot classes (`0..3` slots).
   - Decorations with positive points in any target skill are grouped by slot size (`1..3`) and strictly dominance-pruned (keeping non-negative alternatives when `avoidNegative` is enabled).
4. **Branch-and-Bound Search Order**:
   - Searches in order `Talisman → Chest → Head → Arms → Waist → Legs` so chest points and slots are known before any Torso Up piece is chosen.
   - Suffix upper-bound arrays track remaining maximum points per target skill, remaining maximum slots, and remaining maximum `maxDefense`.
   - Prunes immediately if:
     - Remaining armor points + optimistic jewel points (accounting for potential Torso Up, Secret Arts `+2`, and Talisman Boost `×2`) cannot cover any single target skill deficit or the sum of all positive deficits; or
     - `results.count == maxResults` and maximum achievable `maxDefense` cannot beat the current worst top-K result.
5. **Exact Decoration Solver (`JewelSolver`)**:
   - Models three slot buckets: chest slots (weight `torsoUpCount + 1` when `torsoUpCount > 0`), talisman slots (weight `2` when `hasTalismanBoost`), and normal slots (weight `1`).
   - Uses MRV (most-restricted target skill first) backtracking to place concrete decorations into specific equipment slots, returning exact `[Int]` decoration IDs per `EquipmentSlot` so every result converts directly into an `ArmorSet` (compatible with `ArmorSetDocument` and 31-integer `ASBCode`).
6. **Cancellation & Progress**:
   - Async search periodically checks `Task.isCancelled` and emits progress snapshots for Phase 25's cancellable UI.
