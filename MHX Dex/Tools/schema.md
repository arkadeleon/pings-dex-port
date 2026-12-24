# Database Schema

84 tables. Columns suffixed `_0`…`_8` are localized text (0=English, 1=Chinese Simplified, 2=Chinese Traditional, 3=Japanese, 4=Korean, 5=German, 6=French, 7=Italian, 8=Spanish).

Empty language columns: none.

## `DB_Amr` (3,181 rows)

`Amr_ID` (INTEGER), `BorG` (INTEGER), `MorF` (INTEGER), `Rare` (INTEGER), `Part` (INTEGER), `Slot` (INTEGER), `Def` (INTEGER), `MaxDef` (INTEGER), `Price` (INTEGER), `Res_Fire` (INTEGER), `Res_Water` (INTEGER), `Res_Thunder` (INTEGER), `Res_Ice` (INTEGER), `Res_Dragon` (INTEGER), `Amr_ImgFile` (CHAR(11))

## `DB_Ara` (30 rows)

`Ara_ID` (INTEGER), `QstIcon` (INTEGER), `Loc_ID` (INTEGER), `Reward` (INTEGER), `Player` (INTEGER), `TimeS` (CHAR(5)), `TimeA` (CHAR(5)), `TimeB` (CHAR(5)), `Mon1_ID` (INTEGER), `Mon2_ID` (INTEGER), `Mon3_ID` (INTEGER), `Mon4_ID` (INTEGER), `Mon5_ID` (INTEGER)

## `DB_Ara_Amr` (530 rows)

`ID` (INTEGER), `Ara_ID` (INTEGER), `Amr_ID` (INTEGER), `Type` (CHAR(1))

## `DB_Ara_Itm` (204 rows)

`ID` (INTEGER), `Ara_ID` (INTEGER), `Itm_ID` (INTEGER), `Qty` (INTEGER), `Pct` (FLOAT)

## `DB_Ara_ItmBox` (814 rows)

`ID` (INTEGER), `Ara_ID` (INTEGER), `Itm_ID` (INTEGER), `Qty` (INTEGER), `Type` (CHAR(1))

## `DB_Ara_Wpn` (150 rows)

`ID` (INTEGER), `Ara_ID` (INTEGER), `Wpn_ID` (INTEGER), `Type` (CHAR(1))

## `DB_BGAmmo` (762 rows)

`Wpn_ID` (INTEGER), `A01_1_Qty` (INTEGER), `A01_2_Qty` (INTEGER), `A01_3_Qty` (INTEGER), `A02_1_Qty` (INTEGER), `A02_2_Qty` (INTEGER), `A02_3_Qty` (INTEGER), `A03_1_Qty` (INTEGER), `A03_2_Qty` (INTEGER), `A03_3_Qty` (INTEGER), `A04_1_Qty` (INTEGER), `A04_2_Qty` (INTEGER), `A04_3_Qty` (INTEGER), `A05_1_Qty` (INTEGER), `A05_2_Qty` (INTEGER), `A05_3_Qty` (INTEGER), `A06_1_Qty` (INTEGER), `A07_1_Qty` (INTEGER), `A08_1_Qty` (INTEGER), `A09_1_Qty` (INTEGER), `A10_1_Qty` (INTEGER), `A11_1_Qty` (INTEGER), `A11_2_Qty` (INTEGER), `A12_1_Qty` (INTEGER), `A12_2_Qty` (INTEGER), `A13_1_Qty` (INTEGER), `A13_2_Qty` (INTEGER), `A14_1_Qty` (INTEGER), `A14_2_Qty` (INTEGER), `A15_1_Qty` (INTEGER), `A15_2_Qty` (INTEGER), `A16_1_Qty` (INTEGER), `A17_1_Qty` (INTEGER), `A01_1_Default` (INTEGER), `A01_2_Default` (INTEGER), `A01_3_Default` (INTEGER), `A02_1_Default` (INTEGER), `A02_2_Default` (INTEGER), `A02_3_Default` (INTEGER), `A03_1_Default` (INTEGER), `A03_2_Default` (INTEGER), `A03_3_Default` (INTEGER), `A04_1_Default` (INTEGER), `A04_2_Default` (INTEGER), `A04_3_Default` (INTEGER), `A05_1_Default` (INTEGER), `A05_2_Default` (INTEGER), `A05_3_Default` (INTEGER), `A06_1_Default` (INTEGER), `A07_1_Default` (INTEGER), `A08_1_Default` (INTEGER), `A09_1_Default` (INTEGER), `A10_1_Default` (INTEGER), `A11_1_Default` (INTEGER), `A11_2_Default` (INTEGER), `A12_1_Default` (INTEGER), `A12_2_Default` (INTEGER), `A13_1_Default` (INTEGER), `A13_2_Default` (INTEGER), `A14_1_Default` (INTEGER), `A14_2_Default` (INTEGER), `A15_1_Default` (INTEGER), `A15_2_Default` (INTEGER), `A16_1_Default` (INTEGER), `A17_1_Default` (INTEGER), `A01_1_SpQty` (INTEGER), `A01_2_SpQty` (INTEGER), `A01_3_SpQty` (INTEGER), `A02_1_SpQty` (INTEGER), `A02_2_SpQty` (INTEGER), `A02_3_SpQty` (INTEGER), `A03_1_SpQty` (INTEGER), `A03_2_SpQty` (INTEGER), `A03_3_SpQty` (INTEGER), `A04_1_SpQty` (INTEGER), `A04_2_SpQty` (INTEGER), `A04_3_SpQty` (INTEGER), `A05_1_SpQty` (INTEGER), `A05_2_SpQty` (INTEGER), `A05_3_SpQty` (INTEGER), `A06_1_SpQty` (INTEGER), `A07_1_SpQty` (INTEGER), `A08_1_SpQty` (INTEGER), `A09_1_SpQty` (INTEGER), `A10_1_SpQty` (INTEGER), `A11_1_SpQty` (INTEGER), `A11_2_SpQty` (INTEGER), `A12_1_SpQty` (INTEGER), `A12_2_SpQty` (INTEGER), `A13_1_SpQty` (INTEGER), `A13_2_SpQty` (INTEGER), `A14_1_SpQty` (INTEGER), `A14_2_SpQty` (INTEGER), `A15_1_SpQty` (INTEGER), `A15_2_SpQty` (INTEGER), `A16_1_SpQty` (INTEGER), `A17_1_SpQty` (INTEGER), `A18_1_Qty` (INTEGER), `A19_1_Qty` (INTEGER), `A20_1_Qty` (INTEGER), `A20_2_Qty` (INTEGER), `A21_1_Qty` (INTEGER), `A21_2_Qty` (INTEGER), `A22_1_Qty` (INTEGER), `A22_2_Qty` (INTEGER), `A23_1_Qty` (INTEGER), `A23_2_Qty` (INTEGER), `A25_1_Qty` (INTEGER), `A25_2_Qty` (INTEGER), `A26_1_Qty` (INTEGER), `A26_2_Qty` (INTEGER), `A27_1_Qty` (INTEGER), `A06_2_Qty` (INTEGER), `A07_2_Qty` (INTEGER), `A08_2_Qty` (INTEGER), `A09_2_Qty` (INTEGER), `A10_2_Qty` (INTEGER), `A28_1_Qty` (INTEGER), `A28_2_Qty` (INTEGER), `A29_1_Qty` (INTEGER), `A29_2_Qty` (INTEGER), `A30_1_Qty` (INTEGER), `A30_2_Qty` (INTEGER), `A31_1_Qty` (INTEGER), `A31_2_Qty` (INTEGER), `A32_1_Qty` (INTEGER), `A32_2_Qty` (INTEGER), `A33_1_Qty` (INTEGER), `A33_2_Qty` (INTEGER), `A34_1_Qty` (INTEGER), `A35_1_Qty` (INTEGER), `A36_1_Qty` (INTEGER), `A37_1_Qty` (INTEGER), `A38_1_Qty` (INTEGER), `A39_1_Qty` (INTEGER), `A40_1_Qty` (INTEGER), `A41_1_Qty` (INTEGER), `A24_1_Qty` (INTEGER), `A18_1_SpQty` (INTEGER), `A19_1_SpQty` (INTEGER), `A20_1_SpQty` (INTEGER), `A20_2_SpQty` (INTEGER), `A21_1_SpQty` (INTEGER), `A21_2_SpQty` (INTEGER), `A22_1_SpQty` (INTEGER), `A22_2_SpQty` (INTEGER), `A23_1_SpQty` (INTEGER), `A23_2_SpQty` (INTEGER), `A25_1_SpQty` (INTEGER), `A25_2_SpQty` (INTEGER), `A26_1_SpQty` (INTEGER), `A26_2_SpQty` (INTEGER), `A27_1_SpQty` (INTEGER), `A06_2_SpQty` (INTEGER), `A07_2_SpQty` (INTEGER), `A08_2_SpQty` (INTEGER), `A09_2_SpQty` (INTEGER), `A10_2_SpQty` (INTEGER), `A28_1_SpQty` (INTEGER), `A28_2_SpQty` (INTEGER), `A29_1_SpQty` (INTEGER), `A29_2_SpQty` (INTEGER), `A30_1_SpQty` (INTEGER), `A30_2_SpQty` (INTEGER), `A31_1_SpQty` (INTEGER), `A31_2_SpQty` (INTEGER), `A32_1_SpQty` (INTEGER), `A32_2_SpQty` (INTEGER), `A33_1_SpQty` (INTEGER), `A33_2_SpQty` (INTEGER), `A34_1_SpQty` (INTEGER), `A35_1_SpQty` (INTEGER), `A36_1_SpQty` (INTEGER), `A37_1_SpQty` (INTEGER), `A38_1_SpQty` (INTEGER), `A39_1_SpQty` (INTEGER), `A40_1_SpQty` (INTEGER), `A41_1_SpQty` (INTEGER), `A24_1_SpQty` (INTEGER)

## `DB_CompSkl` (37 rows)

`Skl_ID` (INTEGER), `CompSkl_ID` (INTEGER)

## `DB_HHSong` (75 rows)

`HHSong_ID` (INTEGER), `HHSongRank_ID` (INTEGER), `Note1_ID` (INTEGER), `Note2_ID` (INTEGER), `Note3_ID` (INTEGER), `Note4_ID` (INTEGER), `RecitalEffect_ID` (INTEGER), `Duration` (INTEGER), `Duration_M` (INTEGER), `RecitalEffect2_ID` (INTEGER), `Reload` (INTEGER), `Reload_M` (INTEGER), `Category1_ID` (INTEGER), `Category2_ID` (INTEGER)

## `DB_HHSongtoWpn` (2,553 rows)

`ID` (INTEGER), `Wpn_ID` (INTEGER), `HHSong_ID` (INTEGER), `HHSongRank_ID` (INTEGER)

## `DB_Hfh` (132 rows)

`Hfh_ID` (INTEGER), `Lv_ID` (INTEGER), `Loc_ID` (INTEGER), `Succ` (FLOAT), `BigSucc` (FLOAT), `Fee` (INTEGER), `FeeMargin` (INTEGER), `Mon1_ID` (INTEGER), `Mon2_ID` (INTEGER)

## `DB_ISKinsect` (97 rows)

`ISKinsect_ID` (INTEGER), `Type` (INTEGER), `Rare` (INTEGER), `ImgFile` (CHAR(14))

## `DB_ISKinsectBugSkill` (223 rows)

`ID` (INTEGER), `ISKinsect_ID` (INTEGER), `ISKinsect_BugSkill_ID` (INTEGER)

## `DB_ISKinsectExtractSkill` (147 rows)

`ID` (INTEGER), `ISKinsect_ID` (INTEGER), `ISKinsect_ExtractSkill_ID` (INTEGER)

## `DB_Itm` (1,897 rows)

`Itm_ID` (INTEGER), `Rare` (INTEGER), `Max` (INTEGER), `Sell` (INTEGER), `Buy` (INTEGER), `Hex` (CHAR(4))

## `DB_ItmtoAmr` (12,024 rows)

`ID` (INTEGER), `Amr_ID` (INTEGER), `Itm_ID` (INTEGER), `Qty` (INTEGER)

## `DB_ItmtoCbo` (161 rows)

`Cbo_ID` (INTEGER), `ItmC_ID` (INTEGER), `ItmA_ID` (INTEGER), `ItmB_ID` (INTEGER), `Succ` (CHAR(4)), `Qty` (CHAR(5))

## `DB_ItmtoCboU` (322 rows)

`ID` (INTEGER), `Cbo_ID` (INTEGER), `ItmC_ID` (INTEGER), `ItmA_ID` (INTEGER), `ItmB_ID` (INTEGER), `Succ` (CHAR(4)), `Qty` (CHAR(5))

## `DB_ItmtoHfh` (3,795 rows)

`ID` (INTEGER), `Hfh_ID` (INTEGER), `Itm_ID` (INTEGER), `Qty` (INTEGER), `Pct` (FLOAT), `Type` (CHAR(1))

## `DB_ItmtoISKinsect` (202 rows)

`ID` (INTEGER), `ISKinsect_ID` (INTEGER), `Itm_ID` (INTEGER), `Qty` (INTEGER)

## `DB_ItmtoJew` (661 rows)

`ID` (INTEGER), `Jew_ID` (INTEGER), `Itm_ID` (INTEGER), `Qty` (INTEGER)

## `DB_ItmtoLoc` (4,545 rows)

`ID` (INTEGER), `Loc_ID` (INTEGER), `Loc_Ara_ID` (INTEGER), `Itm_ID` (INTEGER), `Loc_GetType_ID` (INTEGER), `Rank_ID` (INTEGER)

## `DB_ItmtoMon` (3,657 rows)

`ID` (INTEGER), `Mon_ID` (INTEGER), `Mon_GetItmType_ID` (INTEGER), `Itm_ID` (INTEGER), `Qty` (INTEGER), `Pct` (FLOAT), `Rank_ID` (INTEGER)

## `DB_ItmtoPeliAmr` (969 rows)

`ID` (INTEGER), `PeliAmr_ID` (INTEGER), `Itm_ID` (INTEGER), `Qty` (INTEGER)

## `DB_ItmtoPeliTeam` (753 rows)

`PeliTeam_ID` (INTEGER), `Zone_ID` (INTEGER), `Rank_ID` (INTEGER), `Icon` (INTEGER), `Itm_ID` (INTEGER), `Qty` (INTEGER), `Pct` (FLOAT)

## `DB_ItmtoPeliWpn` (575 rows)

`ID` (INTEGER), `PeliWpn_ID` (INTEGER), `Itm_ID` (INTEGER), `Qty` (INTEGER)

## `DB_ItmtoQst` (19,093 rows)

`ID` (INTEGER), `Qst_ID` (INTEGER), `Itm_ID` (INTEGER), `Qty` (INTEGER), `Pct` (FLOAT), `Type` (CHAR(1))

## `DB_ItmtoVet` (359 rows)

`Vet_ID` (INTEGER), `ItmOut_ID` (INTEGER), `ItmIn_ID` (INTEGER), `Pct` (FLOAT), `Loc_ID` (INTEGER)

## `DB_ItmtoWpn` (18,019 rows)

`ID` (INTEGER), `Wpn_ID` (INTEGER), `Itm_ID` (INTEGER), `Qty` (INTEGER), `Type` (CHAR(1))

## `DB_Jew` (252 rows)

`Jew_ID` (INTEGER), `Itm_ID` (INTEGER), `Slot` (INTEGER), `Price` (INTEGER), `SklTree1_ID` (INTEGER), `SklTree1_Pt` (INTEGER), `SklTree2_ID` (INTEGER), `SklTree2_Pt` (INTEGER)

## `DB_Mon_Ail` (840 rows)

`ID` (INTEGER), `Mon_ID` (INTEGER), `Stat_ID` (INTEGER), `TolInitial` (INTEGER), `TolIncrease` (INTEGER), `TolMax` (INTEGER), `Duration` (FLOAT), `Damage` (INTEGER)

## `DB_Mon_Trap` (525 rows)

`ID` (INTEGER), `Mon_ID` (INTEGER), `Trap_ID` (INTEGER), `IsEffect` (INTEGER), `Duration` (FLOAT), `DurationEnraged` (FLOAT), `DurationFatigued` (FLOAT)

## `DB_Mon_Weak` (695 rows)

`MonPart_ID` (INTEGER), `Mon_ID` (INTEGER), `MonPart_Num` (INTEGER), `Cut` (INTEGER), `Impact` (INTEGER), `Shot` (INTEGER), `Fir` (INTEGER), `Wtr` (INTEGER), `Ice` (INTEGER), `Thd` (INTEGER), `Drg` (INTEGER), `Diz` (INTEGER)

## `DB_PeliAmr` (557 rows)

`PeliAmr_ID` (INTEGER), `Part` (INTEGER), `Rare` (INTEGER), `Def` (INTEGER), `Res_Fire` (INTEGER), `Res_Water` (INTEGER), `Res_Thunder` (INTEGER), `Res_Ice` (INTEGER), `Res_Dragon` (INTEGER), `Price` (INTEGER), `ImgFile` (CHAR(50))

## `DB_PeliWpn` (284 rows)

`PeliWpn_ID` (INTEGER), `Part` (INTEGER), `Rare` (INTEGER), `PeliWpn_Type_ID` (INTEGER), `Sharp_ID` (INTEGER), `SpAtk_ID` (INTEGER), `AtkD` (INTEGER), `AtkD_Affinity` (FLOAT), `AtkD_SpAtkPt` (INTEGER), `AtkI` (INTEGER), `AtkI_Affinity` (FLOAT), `AtkI_SpAtkPt` (INTEGER), `Def` (INTEGER), `Price` (INTEGER), `ImgFile` (CHAR(50))

## `DB_Qst` (726 rows)

`Qst_ID` (INTEGER), `QstIcon` (INTEGER), `QstTalk` (INTEGER), `Qst_Lv_ID` (INTEGER), `Qst_Key_ID` (INTEGER), `Qst_Type_ID` (INTEGER), `Loc_ID` (INTEGER), `Mon1_ID` (INTEGER), `Mon2_ID` (INTEGER), `Mon3_ID` (INTEGER), `Mon4_ID` (INTEGER), `Mon5_ID` (INTEGER), `Mon6_ID` (INTEGER), `Mon7_ID` (INTEGER), `Mon8_ID` (INTEGER), `Fee` (INTEGER), `Time` (INTEGER), `Reward` (INTEGER), `HRP` (INTEGER), `Reward2` (INTEGER), `HRP2` (INTEGER)

## `DB_Skl` (269 rows)

`Skl_ID` (INTEGER), `SklTree_ID` (INTEGER), `Pt` (INTEGER)

## `DB_SklTreetoAmr` (7,238 rows)

`ID` (INTEGER), `Amr_ID` (INTEGER), `SklTree_ID` (INTEGER), `Pt` (INTEGER)

## `DB_SklTreetoJew` (448 rows)

`ID` (INTEGER), `Jew_ID` (INTEGER), `Itm_ID` (INTEGER), `SklTree_ID` (INTEGER), `Pt` (INTEGER)

## `DB_Wpn` (6,156 rows)

`Wpn_ID` (INTEGER), `Wpn_Type_ID` (INTEGER), `Child` (INTEGER), `Rare` (INTEGER), `Atk` (INTEGER), `SpAtk1_ID` (INTEGER), `SpAtk1_Pt` (INTEGER), `SpAtk2_ID` (INTEGER), `SpAtk2_Pt` (INTEGER), `Affinity` (FLOAT), `Def` (INTEGER), `Slot` (INTEGER), `ProPx` (INTEGER), `LvUpPx` (INTEGER), `Sharp` (CHAR(16)), `SharpP1` (INTEGER), `GLShotType_ID` (INTEGER), `AxePhial_ID` (INTEGER), `HHNote1_ID` (INTEGER), `HHNote2_ID` (INTEGER), `HHNote3_ID` (INTEGER), `ISKinsectType_ID` (INTEGER), `GunReloadSpd_ID` (INTEGER), `GunSteadiness_ID` (INTEGER), `GunRecoil_ID` (INTEGER), `BowShot_ID` (INTEGER), `BowShotType1_ID` (INTEGER), `BowShotType2_ID` (INTEGER), `BowShotType3_ID` (INTEGER), `BowShotType4_ID` (INTEGER), `ImgFile` (CHAR(7))

## `DB_Wpn_Gun` (32,517 rows)

`ID` (INTEGER), `Wpn_ID` (INTEGER), `Itm_ID` (INTEGER), `LoadQty` (INTEGER), `LoadQtyP` (INTEGER), `Max` (INTEGER), `SpFireQty` (INTEGER), `RapidFireGap_ID` (INTEGER)

## `ID_Amr_Name` (3,182 rows)

`Amr_ID` (INTEGER), `Amr_Name_{0..8}` (CHAR(3))

## `ID_Ara_Name` (31 rows)

`Ara_ID` (INTEGER), `Ara_Name_{0..8}` (CHAR(14))

## `ID_Awd_Des` (101 rows)

`Awd_ID` (INTEGER), `Awd_Des_{0..8}` (CHAR(3)), `Awd_Des_9` (CHAR(50))

## `ID_Awd_Name` (101 rows)

`Awd_ID` (INTEGER), `Awd_Name_{0..8}` (CHAR(3)), `Awd_Name_9` (CHAR(50))

## `ID_Hfh_Name` (133 rows)

`Hfh_ID` (INTEGER), `Hfh_Name_{0..8}` (CHAR(14))

## `ID_ISKinsect_BugSkill` (15 rows)

`ISKinsect_BugSkill_ID` (INTEGER), `ISKinsect_BugSkill_{0..8}` (CHAR(9))

## `ID_ISKinsect_ExtractSkill` (16 rows)

`ISKinsect_ExtractSkill_ID` (INTEGER), `ISKinsect_ExtractSkill_{0..8}` (CHAR(9))

## `ID_ISKinsect_Name` (98 rows)

`ISKinsect_ID` (INTEGER), `ISKinsect_Name_{0..8}` (CHAR(17))

## `ID_Itm_Name` (1,898 rows)

`Itm_ID` (INTEGER), `Itm_Name_{0..8}` (CHAR(25))

## `ID_Loc_Ara` (14 rows)

`Loc_Ara_ID` (INTEGER), `Loc_Ara_{0..8}` (CHAR(7))

## `ID_Loc_GetType` (5 rows)

`Loc_GetType_ID` (INTEGER), `Loc_GetType_{0..8}` (CHAR(12))

## `ID_Loc_Name` (30 rows)

`Loc_ID` (INTEGER), `Loc_Name_{0..8}` (CHAR(16))

## `ID_Mon_GetItmType` (477 rows)

`Mon_GetItmType_ID` (INTEGER), `Mon_GetItmType_{0..8}` (CHAR(3))

## `ID_Mon_Name` (108 rows)

`Mon_ID` (INTEGER), `Mon_Name_{0..8}` (CHAR(16))

## `ID_Mon_Part` (696 rows)

`Mon_Part_ID` (INTEGER), `Mon_Part_{0..8}` (CHAR(30))

## `ID_Mon_PartCond` (696 rows)

`Mon_Part_ID` (INTEGER), `Mon_PartCond_{0..8}` (CHAR(18))

## `ID_PeliAmr_Name` (558 rows)

`PeliAmr_ID` (INTEGER), `PeliAmr_Name_{0..8}` (CHAR(3))

## `ID_PeliTeam_Zone` (7 rows)

`PeliTeam_Zone_ID` (INTEGER), `PeliTeam_Zone_{0..8}` (CHAR(7))

## `ID_PeliWpn_Name` (285 rows)

`PeliWpn_ID` (INTEGER), `PeliWpn_Name_{0..8}` (CHAR(3))

## `ID_PeliWpn_Type` (4 rows)

`PeliWpn_Type_ID` (INTEGER), `PeliWpn_Type_{0..8}` (CHAR(16))

## `ID_Qst_Goal` (727 rows)

`Qst_ID` (INTEGER), `Qst_Goal_{0..8}` (CHAR(30))

## `ID_Qst_Goal2` (727 rows)

`Qst_ID` (INTEGER), `Qst_Goal2_{0..8}` (CHAR(18))

## `ID_Qst_Key` (3 rows)

`Qst_Key_ID` (INTEGER), `Qst_Key_{0..8}` (CHAR(4))

## `ID_Qst_Lv` (31 rows)

`Qst_Lv_ID` (INTEGER), `Qst_Lv_{0..8}` (CHAR(20))

## `ID_Qst_Name` (727 rows)

`Qst_ID` (INTEGER), `Qst_Name_{0..8}` (CHAR(15))

## `ID_Qst_Type` (8 rows)

`Qst_Type_ID` (INTEGER), `Qst_Type_{0..8}` (CHAR(10))

## `ID_Rank` (10 rows)

`Rank_ID` (INTEGER), `Rank_{0..8}` (CHAR(11))

## `ID_SklTree_Name` (149 rows)

`SklTree_ID` (INTEGER), `SklTree_Name_{0..8}` (CHAR(10))

## `ID_Skl_Des` (270 rows)

`Skl_ID` (INTEGER), `Skl_Des_{0..8}` (CHAR(129))

## `ID_Skl_Name` (270 rows)

`Skl_ID` (INTEGER), `Skl_Name_{0..8}` (CHAR(17))

## `ID_Star` (6 rows)

`Star_ID` (INTEGER), `Star_White` (CHAR(5)), `Star_Black` (CHAR(5))

## `ID_Wpn_AxePhial` (8 rows)

`Wpn_AxePhial_ID` (INTEGER), `Wpn_AxePhial_{0..8}` (CHAR(7))

## `ID_Wpn_BowShot` (5 rows)

`Wpn_BowShot_ID` (INTEGER), `Wpn_BowShot_{0..8}` (CHAR(5))

## `ID_Wpn_GunRecoil` (5 rows)

`Wpn_GunRecoil_ID` (INTEGER), `Wpn_GunRecoil_{0..8}` (CHAR(7))

## `ID_Wpn_GunReloadSpd` (6 rows)

`Wpn_GunReloadSpd_ID` (INTEGER), `Wpn_GunReloadSpd_{0..8}` (CHAR(7))

## `ID_Wpn_GunSteadiness` (8 rows)

`Wpn_GunSteadiness_ID` (INTEGER), `Wpn_GunSteadiness_{0..8}` (CHAR(9))

## `ID_Wpn_HHSongCategory` (7 rows)

`Wpn_HHSongCategory_ID` (INTEGER), `Wpn_HHSongCategory_{0..8}` (CHAR(10))

## `ID_Wpn_ISKinsectType` (3 rows)

`Wpn_ISKinsectType_ID` (INTEGER), `Wpn_ISKinsectType_{0..8}` (CHAR(7))

## `ID_Wpn_Name` (6,157 rows)

`Wpn_ID` (INTEGER), `Wpn_Name_{0..8}` (CHAR(3))

## `ID_Wpn_RapidFireGap` (5 rows)

`Wpn_RapidFireGap_ID` (INTEGER), `Wpn_RapidFireGap_{0..8}` (CHAR(6))

## `ID_Wpn_RecitalEffect` (65 rows)

`Wpn_RecitalEffect_ID` (INTEGER), `Wpn_RecitalEffect_{0..8}` (CHAR(50))

## `ID_Wpn_ShotType` (43 rows)

`Wpn_ShotType_ID` (INTEGER), `Wpn_ShotType_{0..8}` (CHAR(9))

## `ID_Wpn_SpAtk` (10 rows)

`Wpn_SpAtk_ID` (INTEGER), `Wpn_SpAtk_{0..8}` (CHAR(5))
