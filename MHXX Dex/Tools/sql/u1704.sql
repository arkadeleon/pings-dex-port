-- Class 'ᜄ' (141 queries)

-- method #1 ᜘
SELECT * FROM ID_Loc_Name;
SELECT * FROM ID_Loc_GetType;
SELECT * FROM ID_Loc_Ara;
SELECT * FROM ID_SklTree_Name;
SELECT * FROM ID_Mon_Name;
SELECT * FROM ID_Qst_Lv;
SELECT * FROM ID_Qst_Type;
SELECT * FROM ID_Qst_Key;
SELECT * FROM ID_Wpn_SpAtk;
SELECT * FROM ID_Wpn_Name;
SELECT Wpn_ID, Wpn_Type_ID, Rare FROM DB_Wpn;
SELECT * FROM ID_Wpn_HHSongCategory;
SELECT Skl_ID, SklTree_ID, Pt FROM DB_Skl;
SELECT * FROM ID_Skl_Name;
SELECT * FROM ID_Awd_Name;
SELECT * FROM ID_Awd_Des;
SELECT * FROM DB_Amr;
SELECT * FROM ID_Amr_Name;
SELECT * FROM ID_ISKinsect_Name;
SELECT ISKinsect_ID, Type, Rare FROM DB_ISKinsect;
SELECT * FROM ID_PeliTeam_Zone;
SELECT * FROM ID_Rank;
SELECT Amr_ImgFile, Amr_ID FROM DB_Amr;
SELECT ImgFile, PeliAmr_ID FROM DB_PeliAmr;
SELECT ImgFile, PeliWpn_ID FROM DB_PeliWpn;
SELECT * FROM ID_Itm_Name WHERE Itm_ID BETWEEN 99 AND 130;
SELECT * FROM ID_Wpn_BowShot WHERE Wpn_BowShot_ID BETWEEN 1 AND 3;
SELECT * FROM ID_Wpn_AxePhial WHERE Wpn_AxePhial_ID > 0;
SELECT * FROM ID_Wpn_ShotType WHERE Wpn_ShotType_ID BETWEEN 36 AND 38;
SELECT ImgFile, Wpn_ID FROM DB_Wpn;
SELECT ImgFile, ISKinsect_ID FROM DB_ISKinsect;

-- method #2 ᜗
SELECT Cbo_ID, ItmC_ID, ItmC_Name, ItmA_ID, ItmA_Name, ItmB_ID, ItmB_Name, Succ, Qty FROM (SELECT Cbo_ID, ItmC_ID, ItmA_ID, ItmB_ID, Succ, Qty FROM DB_ItmtoCbo) AS A, (SELECT Itm_ID, Itm_Name_{lang} AS ItmC_Name FROM ID_Itm_Name) AS B, (SELECT Itm_ID, Itm_Name_{lang} AS ItmA_Name FROM ID_Itm_Name) AS C, (SELECT Itm_ID, Itm_Name_{lang} AS ItmB_Name FROM ID_Itm_Name) AS D WHERE A.ItmC_ID = B.Itm_ID AND A.ItmA_ID = C.Itm_ID AND A.ItmB_ID = D.Itm_ID;

-- method #4 ᜖
SELECT Vet_ID, ItmOut_ID, ItmOut_Name, ItmIn_ID, ItmIn_Name, Pct, A.Loc_ID AS Loc_ID, Loc_Name FROM (SELECT * FROM DB_ItmtoVet) AS A, (SELECT Itm_ID, Itm_Name_{lang} AS ItmOut_Name FROM ID_Itm_Name) AS B, (SELECT Itm_ID, Itm_Name_{lang} AS ItmIn_Name FROM ID_Itm_Name) AS C, (SELECT Loc_ID, Loc_Name_{lang} AS Loc_Name FROM ID_Loc_Name) AS D WHERE A.ItmOut_ID = B.Itm_ID AND A.ItmIn_ID = C.Itm_ID AND A.Loc_ID = D.Loc_ID ORDER BY Vet_ID;

-- method #6 ᜕
SELECT A.Skl_ID AS Skl_ID, Skl_Name, A.SklTree_ID AS SklTree_ID, SklTree_Name, Pt, Skl_Des FROM (SELECT Skl_ID, SklTree_ID, Pt FROM DB_Skl) AS A, (SELECT Skl_ID, Skl_Name_{lang} AS Skl_Name FROM ID_Skl_Name) AS B, (SELECT SklTree_ID, SklTree_Name_{lang} AS SklTree_Name FROM ID_SklTree_Name) AS C, (SELECT Skl_ID, Skl_Des_{lang} AS Skl_Des FROM ID_Skl_Des) AS D WHERE A.Skl_ID = B.Skl_ID AND A.SklTree_ID = C.SklTree_ID AND A.Skl_ID = D.Skl_ID;

-- method #8 ᜦ
SELECT Pt, A.Amr_ID AS Amr_ID, Rare, Part, Amr_Name, Slot, Def FROM (SELECT ID, Amr_ID, Pt FROM DB_SklTreetoAmr WHERE SklTree_ID = {arg0}) AS A, (SELECT Amr_ID, Rare, Part, Slot, Def FROM DB_Amr) AS B, (SELECT Amr_ID, Amr_Name_{lang} AS Amr_Name FROM ID_Amr_Name) AS C WHERE A.Amr_ID = B.Amr_ID AND A.Amr_ID = C.Amr_ID ORDER BY ID;

-- method #9 ᜥ
SELECT Pt, A.Jew_ID AS Jew_ID, C.Itm_ID AS Itm_ID, Jew_Name, Slot FROM (SELECT ID, Jew_ID, Pt FROM DB_SklTreetoJew WHERE SklTree_ID = {arg0}) AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Jew_Name FROM ID_Itm_Name) AS B, (SELECT Jew_ID, Itm_ID, Slot FROM DB_Jew) AS C WHERE A.Jew_ID = C.Jew_ID AND C.Itm_ID = B.Itm_ID ORDER BY ID;

-- method #10 ᜔
SELECT Jew_ID, A.Itm_ID AS Itm_ID, Jew_Name, Slot, Price, SklTree1_ID, SklTree1_Name, SklTree1_Pt, SklTree2_ID, SklTree2_Name, SklTree2_Pt FROM (SELECT Jew_ID, Itm_ID, Slot, Price, SklTree1_ID, SklTree1_Pt, SklTree2_ID, SklTree2_Pt FROM DB_Jew) AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Jew_Name FROM ID_Itm_Name) AS B, (SELECT SklTree_ID, SklTree_Name_{lang} AS SklTree1_Name FROM ID_SklTree_Name) AS C, (SELECT SklTree_ID, SklTree_Name_{lang} AS SklTree2_Name FROM ID_SklTree_Name) AS D WHERE A.Itm_ID = B.Itm_ID AND A.SklTree1_ID = C.SklTree_ID AND A.SklTree2_ID = D.SklTree_ID ORDER BY Jew_ID;

-- method #12 ᜤ
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty FROM (SELECT ID, Itm_ID, Qty FROM DB_ItmtoJew WHERE Jew_ID = {arg0}) AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY ID;

-- method #13 ᜓ
SELECT A.Amr_ID AS Amr_ID, Amr_Name, BorG, MorF, Rare, Part, Slot, Def, MaxDef, Res_Fire, Res_Water, Res_Thunder, Res_Ice, Res_Dragon, Price FROM (SELECT Amr_ID, BorG, MorF, Rare, Part, Slot, Def, MaxDef, Price , Res_Fire, Res_Water, Res_Thunder, Res_Ice, Res_Dragon FROM DB_Amr WHERE Amr_ID = 0) AS A, (SELECT Amr_ID, Amr_Name_{lang} AS Amr_Name FROM ID_Amr_Name) AS B WHERE A.Amr_ID = B.Amr_ID ORDER BY A.Amr_ID;

-- method #15 ᜣ
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty FROM (SELECT ID, Itm_ID, Qty FROM DB_ItmtoAmr WHERE Amr_ID = {arg0}) AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY ID;

-- method #16 ᜢ
SELECT A.SklTree_ID AS SklTree_ID, SklTree_Name, Pt FROM (SELECT ID, SklTree_ID, Pt FROM DB_SklTreetoAmr WHERE Amr_ID = {arg0}) AS A, (SELECT SklTree_ID, SklTree_Name_{lang} AS SklTree_Name FROM ID_SklTree_Name) AS B WHERE A.SklTree_ID = B.SklTree_ID ORDER BY ID;

-- method #17 ᜒ
SELECT Mon_ID, Mon_Name_{lang} AS Mon_Name FROM ID_Mon_Name WHERE Mon_ID BETWEEN 1 AND  ORDER BY Mon_ID;

-- method #19 ᜡ
SELECT MonPart_Num, MonPart_Name, MonPartCond_Name, Cut, Impact, Shot, Fir, Wtr, Thd, Ice, Drg, Diz FROM (SELECT MonPart_ID, Mon_ID, MonPart_Num, Cut, Impact, Shot, Fir, Wtr, Thd, Ice, Drg, Diz FROM DB_Mon_Weak WHERE Mon_ID = {arg0}) AS A, (SELECT Mon_Part_ID, Mon_Part_{lang} AS MonPart_Name FROM ID_Mon_Part) AS B, (SELECT Mon_Part_ID, Mon_PartCond_{lang} AS MonPartCond_Name FROM ID_Mon_PartCond) AS C WHERE A.MonPart_ID = B.Mon_Part_ID AND A.MonPart_ID = C.Mon_Part_ID ORDER BY A.MonPart_ID;
SELECT Stat_ID, Duration, TolInitial, TolIncrease, TolMax, Damage FROM DB_Mon_Ail WHERE Mon_ID = {arg0} AND Stat_ID <>12 ORDER BY ID;
SELECT Trap_ID, IsEffect_Text, Duration, DurationEnraged, DurationFatigued FROM (SELECT ID, Trap_ID, IsEffect, Duration, DurationEnraged, DurationFatigued FROM DB_Mon_Trap WHERE Mon_ID = {arg0}) AS A, (SELECT Star_ID, Star_White AS IsEffect_Text FROM ID_Star) AS B WHERE A.IsEffect = B.Star_ID ORDER BY ID;

-- method #20 ᜠ
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty, Pct, Mon_GetItmType FROM (SELECT ID, Itm_ID, Qty, Pct, Mon_GetItmType_ID FROM DB_ItmtoMon WHERE Itm_ID <> -1 AND Mon_ID = {arg0} AND Rank_ID = 1) AS A, (SELECT Mon_GetItmType_ID, Mon_GetItmType_{lang} AS Mon_GetItmType FROM ID_Mon_GetItmType) AS B, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS C WHERE A.Mon_GetItmType_ID = B.Mon_GetItmType_ID AND A.Itm_ID = C.Itm_ID ORDER BY ID;
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty, Pct, Mon_GetItmType FROM (SELECT ID, Itm_ID, Qty, Pct, Mon_GetItmType_ID FROM DB_ItmtoMon WHERE Itm_ID <> -1 AND Mon_ID = {arg0} AND Rank_ID = 2) AS A, (SELECT Mon_GetItmType_ID, Mon_GetItmType_{lang} AS Mon_GetItmType FROM ID_Mon_GetItmType) AS B, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS C WHERE A.Mon_GetItmType_ID = B.Mon_GetItmType_ID AND A.Itm_ID = C.Itm_ID ORDER BY ID;
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty, Pct, Mon_GetItmType FROM (SELECT ID, Itm_ID, Qty, Pct, Mon_GetItmType_ID FROM DB_ItmtoMon WHERE Itm_ID <> -1 AND Mon_ID = {arg0} AND Rank_ID = 3) AS A, (SELECT Mon_GetItmType_ID, Mon_GetItmType_{lang} AS Mon_GetItmType FROM ID_Mon_GetItmType) AS B, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS C WHERE A.Mon_GetItmType_ID = B.Mon_GetItmType_ID AND A.Itm_ID = C.Itm_ID ORDER BY ID;
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty, Pct, Mon_GetItmType FROM (SELECT ID, Itm_ID, Qty, Pct, Mon_GetItmType_ID FROM DB_ItmtoMon WHERE Itm_ID <> -1 AND Mon_ID = {arg0} AND Rank_ID = 4) AS A, (SELECT Mon_GetItmType_ID, Mon_GetItmType_{lang} AS Mon_GetItmType FROM ID_Mon_GetItmType) AS B, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS C WHERE A.Mon_GetItmType_ID = B.Mon_GetItmType_ID AND A.Itm_ID = C.Itm_ID ORDER BY ID;
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty, Pct, Mon_GetItmType FROM (SELECT ID, Itm_ID, Qty, Pct, Mon_GetItmType_ID FROM DB_ItmtoMon WHERE Itm_ID <> -1 AND Mon_ID = {arg0} AND Rank_ID = 5) AS A, (SELECT Mon_GetItmType_ID, Mon_GetItmType_{lang} AS Mon_GetItmType FROM ID_Mon_GetItmType) AS B, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS C WHERE A.Mon_GetItmType_ID = B.Mon_GetItmType_ID AND A.Itm_ID = C.Itm_ID ORDER BY ID;
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty, Pct, Mon_GetItmType FROM (SELECT ID, Itm_ID, Qty, Pct, Mon_GetItmType_ID FROM DB_ItmtoMon WHERE Itm_ID <> -1 AND Mon_ID = {arg0} AND Rank_ID = 6) AS A, (SELECT Mon_GetItmType_ID, Mon_GetItmType_{lang} AS Mon_GetItmType FROM ID_Mon_GetItmType) AS B, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS C WHERE A.Mon_GetItmType_ID = B.Mon_GetItmType_ID AND A.Itm_ID = C.Itm_ID ORDER BY ID;
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty, Pct, Mon_GetItmType FROM (SELECT ID, Itm_ID, Qty, Pct, Mon_GetItmType_ID FROM DB_ItmtoMon WHERE Itm_ID <> -1 AND Mon_ID = {arg0} AND Rank_ID = 7) AS A, (SELECT Mon_GetItmType_ID, Mon_GetItmType_{lang} AS Mon_GetItmType FROM ID_Mon_GetItmType) AS B, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS C WHERE A.Mon_GetItmType_ID = B.Mon_GetItmType_ID AND A.Itm_ID = C.Itm_ID ORDER BY ID;
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty, Pct, Mon_GetItmType FROM (SELECT ID, Itm_ID, Qty, Pct, Mon_GetItmType_ID FROM DB_ItmtoMon WHERE Itm_ID <> -1 AND Mon_ID = {arg0} AND Rank_ID = 8) AS A, (SELECT Mon_GetItmType_ID, Mon_GetItmType_{lang} AS Mon_GetItmType FROM ID_Mon_GetItmType) AS B, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS C WHERE A.Mon_GetItmType_ID = B.Mon_GetItmType_ID AND A.Itm_ID = C.Itm_ID ORDER BY ID;
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty, Pct, Mon_GetItmType FROM (SELECT ID, Itm_ID, Qty, Pct, Mon_GetItmType_ID FROM DB_ItmtoMon WHERE Itm_ID <> -1 AND Mon_ID = {arg0} AND Rank_ID = 9) AS A, (SELECT Mon_GetItmType_ID, Mon_GetItmType_{lang} AS Mon_GetItmType FROM ID_Mon_GetItmType) AS B, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS C WHERE A.Mon_GetItmType_ID = B.Mon_GetItmType_ID AND A.Itm_ID = C.Itm_ID ORDER BY ID;
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty, Pct, Mon_GetItmType FROM (SELECT ID, Itm_ID, Qty, Pct, Mon_GetItmType_ID FROM DB_ItmtoMon WHERE Itm_ID <> -1 AND Mon_ID = {arg0} AND Rank_ID = 10) AS A, (SELECT Mon_GetItmType_ID, Mon_GetItmType_{lang} AS Mon_GetItmType FROM ID_Mon_GetItmType) AS B, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS C WHERE A.Mon_GetItmType_ID = B.Mon_GetItmType_ID AND A.Itm_ID = C.Itm_ID ORDER BY ID;
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty, Pct, Mon_GetItmType FROM (SELECT ID, Itm_ID, Qty, Pct, Mon_GetItmType_ID FROM DB_ItmtoMon WHERE Itm_ID <> -1 AND Mon_ID = {arg0} AND Rank_ID = 11) AS A, (SELECT Mon_GetItmType_ID, Mon_GetItmType_{lang} AS Mon_GetItmType FROM ID_Mon_GetItmType) AS B, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS C WHERE A.Mon_GetItmType_ID = B.Mon_GetItmType_ID AND A.Itm_ID = C.Itm_ID ORDER BY ID;
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty, Pct, Mon_GetItmType FROM (SELECT ID, Itm_ID, Qty, Pct, Mon_GetItmType_ID FROM DB_ItmtoMon WHERE Itm_ID <> -1 AND Mon_ID = {arg0} AND Rank_ID = 12) AS A, (SELECT Mon_GetItmType_ID, Mon_GetItmType_{lang} AS Mon_GetItmType FROM ID_Mon_GetItmType) AS B, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS C WHERE A.Mon_GetItmType_ID = B.Mon_GetItmType_ID AND A.Itm_ID = C.Itm_ID ORDER BY ID;

-- method #21 ᜑ
SELECT A.PeliAmr_ID AS PeliAmr_ID, PeliAmr_Name, Part, Rare, Def, Res_Fire, Res_Water, Res_Thunder, Res_Ice, Res_Dragon, Price FROM (SELECT * FROM DB_PeliAmr WHERE PeliAmr_ID = 0) AS A, (SELECT PeliAmr_ID, PeliAmr_Name_{lang} AS PeliAmr_Name FROM ID_PeliAmr_Name) AS B WHERE A.PeliAmr_ID = B.PeliAmr_ID ORDER BY A.PeliAmr_ID;

-- method #23 ᜟ
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty FROM (SELECT ID, Itm_ID, Qty FROM DB_ItmtoPeliAmr WHERE PeliAmr_ID = {arg0}) AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY ID;

-- method #24 ᜐ
SELECT A.PeliWpn_ID AS PeliWpn_ID, PeliWpn_Name, Part, Rare, PeliWpn_Type, Sharp_ID, SpAtk_ID, AtkD, AtkD_Affinity, AtkD_SpAtkPt, NULL 'AtkD_SpAtk', AtkI, AtkI_Affinity, AtkI_SpAtkPt, NULL 'AtkI_SpAtk', Def, Price FROM (SELECT * FROM DB_PeliWpn WHERE PeliWpn_ID = 0) AS A, (SELECT PeliWpn_Type_ID, PeliWpn_Type_{lang} AS PeliWpn_Type FROM ID_PeliWpn_Type) AS B, (SELECT PeliWpn_ID, PeliWpn_Name_{lang} AS PeliWpn_Name FROM ID_PeliWpn_Name) AS C WHERE A.PeliWpn_Type_ID = B.PeliWpn_Type_ID AND A.PeliWpn_ID = C.PeliWpn_ID ORDER BY A.PeliWpn_ID;

-- method #26 ᜞
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty FROM (SELECT ID, Itm_ID, Qty FROM DB_ItmtoPeliWpn WHERE PeliWpn_ID = {arg0}) AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY ID;

-- method #27 ᜝
SELECT Loc_Ara, A.Itm_ID AS Itm_ID, Itm_Name, Loc_GetType_ID FROM (SELECT ID, Loc_ID, Loc_Ara_ID, Itm_ID, Loc_GetType_ID, Rank_ID FROM DB_ItmtoLoc) AS A, (SELECT Loc_Ara_ID, Loc_Ara_{lang} AS Loc_Ara FROM ID_Loc_Ara) AS B, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS C WHERE A.Loc_Ara_ID = B.Loc_Ara_ID AND A.Itm_ID = C.Itm_ID AND Loc_ID = {arg0} AND Rank_ID = 1 ORDER BY ID;
SELECT Loc_Ara, A.Itm_ID AS Itm_ID, Itm_Name, Loc_GetType_ID FROM (SELECT ID, Loc_ID, Loc_Ara_ID, Itm_ID, Loc_GetType_ID, Rank_ID FROM DB_ItmtoLoc) AS A, (SELECT Loc_Ara_ID, Loc_Ara_{lang} AS Loc_Ara FROM ID_Loc_Ara) AS B, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS C WHERE A.Loc_Ara_ID = B.Loc_Ara_ID AND A.Itm_ID = C.Itm_ID AND Loc_ID = {arg0} AND Rank_ID = 2 ORDER BY ID;
SELECT Loc_Ara, A.Itm_ID AS Itm_ID, Itm_Name, Loc_GetType_ID FROM (SELECT ID, Loc_ID, Loc_Ara_ID, Itm_ID, Loc_GetType_ID, Rank_ID FROM DB_ItmtoLoc) AS A, (SELECT Loc_Ara_ID, Loc_Ara_{lang} AS Loc_Ara FROM ID_Loc_Ara) AS B, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS C WHERE A.Loc_Ara_ID = B.Loc_Ara_ID AND A.Itm_ID = C.Itm_ID AND Loc_ID = {arg0} AND Rank_ID = 3 ORDER BY ID;

-- method #29 ᜏ
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Rare, Max, Sell, Buy, Hex FROM (SELECT Itm_ID, Rare, Max, Sell, Buy, Hex FROM DB_Itm WHERE Itm_ID <= ) AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY A.Itm_ID;

-- method #31 ᜜
SELECT Rank, A.Loc_ID AS Loc_ID, Loc_Name, Loc_Ara, Loc_GetType_ID FROM (SELECT ID, Loc_ID, Loc_Ara_ID, Loc_GetType_ID, Rank_ID FROM DB_ItmtoLoc WHERE Itm_ID = {arg0}) AS A, (SELECT Loc_ID, Loc_Name_{lang} AS Loc_Name FROM ID_Loc_Name) AS B, (SELECT Loc_Ara_ID, Loc_Ara_{lang} AS Loc_Ara FROM ID_Loc_Ara) AS C, (SELECT Rank_ID, Rank_{lang} AS Rank FROM ID_Rank) AS D WHERE A.Loc_ID = B.Loc_ID AND A.Loc_Ara_ID = C.Loc_Ara_ID AND A.Rank_ID = D.Rank_ID ORDER BY ID;

-- method #32 ᜛
SELECT Qty, A.Jew_ID AS Jew_ID, C.Itm_ID AS Itm_ID, Jew_Name FROM (SELECT ID, Jew_ID, Itm_ID, Qty FROM DB_ItmtoJew WHERE Itm_ID = {arg0}) AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Jew_Name FROM ID_Itm_Name) AS B, (SELECT Jew_ID, Itm_ID FROM DB_Jew) AS C WHERE A.Jew_ID = C.Jew_ID AND C.Itm_ID = B.Itm_ID ORDER BY ID;

-- method #33 ᜚
SELECT Qty, A.Amr_ID AS Amr_ID, Rare, Part, Amr_Name FROM (SELECT ID, Amr_ID, Qty FROM DB_ItmtoAmr WHERE Itm_ID = {arg0}) AS A, (SELECT Amr_ID, Rare, Part FROM DB_Amr) AS B, (SELECT Amr_ID, Amr_Name_{lang} AS Amr_Name FROM ID_Amr_Name) AS C WHERE A.Amr_ID = B.Amr_ID AND A.Amr_ID = C.Amr_ID ORDER BY ID;

-- method #34 ᜙
SELECT Cbo_ID, Qty, Succ, ItmA_ID, ItmA_Name, ItmB_ID, ItmB_Name FROM (SELECT Cbo_ID, Qty, Succ, ItmA_ID, ItmB_ID FROM DB_ItmtoCbo WHERE ItmC_ID = {arg0}) AS A, (SELECT Itm_ID, Itm_Name_{lang} AS ItmA_Name FROM ID_Itm_Name) AS B, (SELECT Itm_ID, Itm_Name_{lang} AS ItmB_Name FROM ID_Itm_Name) AS C WHERE A.ItmA_ID = B.Itm_ID AND A.ItmB_ID = C.Itm_ID ORDER BY Cbo_ID;

-- method #35 ᜘
SELECT Cbo_ID, ItmC_ID, ItmC_Name, ItmB_ID, ItmB_Name, Succ FROM (SELECT Cbo_ID, ItmC_ID, ItmB_ID, Succ FROM DB_ItmtoCboU WHERE ItmA_ID = {arg0}) AS A, (SELECT Itm_ID, Itm_Name_{lang} AS ItmC_Name FROM ID_Itm_Name) AS B, (SELECT Itm_ID, Itm_Name_{lang} AS ItmB_Name FROM ID_Itm_Name) AS C WHERE A.ItmC_ID = B.Itm_ID AND A.ItmB_ID = C.Itm_ID ORDER BY Cbo_ID;

-- method #36 ᜗
SELECT Vet_ID, Pct, ItmOut_ID, ItmOut_Name, A.Loc_ID AS Loc_ID, Loc_Name FROM (SELECT Vet_ID, Pct, ItmOut_ID, Loc_ID FROM DB_ItmtoVet WHERE ItmIn_ID = {arg0}) AS A, (SELECT Itm_ID, Itm_Name_{lang} AS ItmOut_Name FROM ID_Itm_Name) AS B, (SELECT Loc_ID, Loc_Name_{lang} AS Loc_Name FROM ID_Loc_Name) AS C WHERE A.ItmOut_ID = B.Itm_ID AND A.Loc_ID = C.Loc_ID ORDER BY Vet_ID;

-- method #37 ᜖
SELECT Vet_ID, Pct, ItmIn_ID, ItmIn_Name, A.Loc_ID AS Loc_ID, Loc_Name FROM (SELECT Vet_ID, Pct, ItmIn_ID, Loc_ID FROM DB_ItmtoVet WHERE ItmOut_ID = {arg0}) AS A, (SELECT Itm_ID, Itm_Name_{lang} AS ItmIn_Name FROM ID_Itm_Name) AS B, (SELECT Loc_ID, Loc_Name_{lang} AS Loc_Name FROM ID_Loc_Name) AS C WHERE A.ItmIn_ID = B.Itm_ID AND A.Loc_ID = C.Loc_ID ORDER BY Vet_ID;

-- method #38 ᜕
SELECT A.Qst_ID AS Qst_ID, Qty, Pct, Qst_Lv, Qst_Name, Type FROM (SELECT ID, Qst_ID, Qty, Pct, Type FROM DB_ItmtoQst WHERE Itm_ID = {arg0}) AS A, (SELECT Qst_ID, Qst_Lv_ID FROM DB_Qst) AS B, (SELECT Qst_ID, Qst_Name_{lang} AS Qst_Name FROM ID_Qst_Name) AS C, (SELECT Qst_Lv_ID, Qst_Lv_{lang} AS Qst_Lv FROM ID_Qst_Lv) AS D WHERE A.Qst_ID = B.Qst_ID AND B.Qst_ID = C.Qst_ID AND B.Qst_Lv_ID = D.Qst_Lv_ID ORDER BY ID;

-- method #39 ᜔
SELECT Qty, A.PeliAmr_ID AS PeliAmr_ID, Rare, Part, PeliAmr_Name FROM (SELECT ID, PeliAmr_ID, Qty FROM DB_ItmtoPeliAmr WHERE Itm_ID = {arg0}) AS A, (SELECT PeliAmr_ID, Rare, Part FROM DB_PeliAmr) AS B, (SELECT PeliAmr_ID, PeliAmr_Name_{lang} AS PeliAmr_Name FROM ID_PeliAmr_Name) AS C WHERE A.PeliAmr_ID = B.PeliAmr_ID AND A.PeliAmr_ID = C.PeliAmr_ID ORDER BY ID;

-- method #40 ᜓ
SELECT Qty, A.PeliWpn_ID AS PeliWpn_ID, Rare, Part, PeliWpn_Name FROM (SELECT ID, PeliWpn_ID, Qty FROM DB_ItmtoPeliWpn WHERE Itm_ID = {arg0}) AS A, (SELECT PeliWpn_ID, Rare, Part FROM DB_PeliWpn) AS B, (SELECT PeliWpn_ID, PeliWpn_Name_{lang} AS PeliWpn_Name FROM ID_PeliWpn_Name) AS C WHERE A.PeliWpn_ID = B.PeliWpn_ID AND A.PeliWpn_ID = C.PeliWpn_ID ORDER BY ID;

-- method #41 ᜒ
SELECT Qty, A.Wpn_ID AS Wpn_ID, Wpn_Type_ID, Rare, Wpn_Name, Type FROM (SELECT ID, Wpn_ID, Qty, Type FROM DB_ItmtoWpn WHERE Itm_ID = {arg0}) AS A, (SELECT Wpn_ID, Wpn_Type_ID, Rare FROM DB_Wpn) AS B, (SELECT Wpn_ID, Wpn_Name_{lang} AS Wpn_Name FROM ID_Wpn_Name) AS C WHERE A.Wpn_ID = B.Wpn_ID AND A.Wpn_ID = C.Wpn_ID ORDER BY ID;

-- method #42 ᜑ
SELECT Qty, Pct, A.Mon_ID AS Mon_ID, Rank, Mon_GetItmType FROM (SELECT ID, Mon_ID, Mon_GetItmType_ID, Qty, Pct, Rank_ID FROM DB_ItmtoMon WHERE Itm_ID = {arg0}) AS A, (SELECT Mon_GetItmType_ID, Mon_GetItmType_{lang} AS Mon_GetItmType FROM ID_Mon_GetItmType) AS C, (SELECT Rank_ID, Rank_{lang} AS Rank FROM ID_Rank) AS D WHERE A.Mon_GetItmType_ID = C.Mon_GetItmType_ID AND A.Rank_ID = D.Rank_ID ORDER BY ID;

-- method #43 ᜐ
SELECT Qty, Pct, A.Ara_ID AS Ara_ID, Ara_Name FROM (SELECT ID, Qty, Pct, Ara_ID FROM DB_Ara_Itm WHERE Itm_ID = {arg0}) AS A, (SELECT Ara_ID, Ara_Name_{lang} AS Ara_Name FROM ID_Ara_Name) AS B WHERE A.Ara_ID = B.Ara_ID ORDER BY ID;

-- method #44 ᜏ
SELECT A.Hfh_ID AS Hfh_ID, Qty, Pct, Hfh_Lv, Hfh_Name, Type FROM (SELECT ID, Hfh_ID, Itm_ID, Qty, Pct, Type FROM DB_ItmtoHfh WHERE Itm_ID = {arg0}) AS A, (SELECT Hfh_ID, Lv_ID FROM DB_Hfh) AS B, (SELECT Hfh_ID, Hfh_Name_{lang} AS Hfh_Name FROM ID_Hfh_Name) AS C, (SELECT Qst_Lv_ID, Qst_Lv_{lang} AS Hfh_Lv FROM ID_Qst_Lv) AS D WHERE A.Hfh_ID = B.Hfh_ID AND A.Hfh_ID = C.Hfh_ID AND B.Lv_ID = D.Qst_Lv_ID ORDER BY ID;

-- method #45 ᜎ
SELECT PeliTeam_ID, Qty, Pct, Zone, Icon, Rank FROM (SELECT * FROM DB_ItmtoPeliTeam WHERE Itm_ID = {arg0}) AS A, (SELECT Rank_ID, Rank_{lang} AS Rank FROM ID_Rank) AS B, (SELECT PeliTeam_Zone_ID, PeliTeam_Zone_{lang} AS Zone FROM ID_PeliTeam_Zone) AS C WHERE A.Rank_ID = B.Rank_ID AND A.Zone_ID = C.PeliTeam_Zone_ID ORDER BY PeliTeam_ID;

-- method #46 ᜎ
SELECT A.Amr_ID AS Amr_ID, Rare, Part, Amr_Name, BorG, MorF, Def, Slot, NULL 'Pt' FROM (SELECT Amr_ID, Rare, Part, BorG, MorF, Slot, Def FROM DB_Amr) AS A, (SELECT Amr_ID, Amr_Name_{lang} AS Amr_Name FROM ID_Amr_Name) AS B WHERE A.Amr_ID = B.Amr_ID ORDER BY A.Amr_ID;

-- method #48 ᜍ
SELECT B.Jew_ID AS Jew_ID, A.Itm_ID AS Itm_ID, Jew_Name, Slot, NULL 'Pt' FROM (SELECT Itm_ID, Itm_Name_{lang} AS Jew_Name FROM ID_Itm_Name) AS A, (SELECT Jew_ID, Itm_ID, Slot FROM DB_Jew) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY Jew_ID;

-- method #50 ᜍ
SELECT SklTree_ID, Pt FROM DB_SklTreetoAmr WHERE Amr_ID = {arg0};

-- method #51 ᜌ
SELECT SklTree_ID, Pt FROM DB_SklTreetoJew WHERE Jew_ID = {arg0};

-- method #52 ᜌ
SELECT Itm_ID, NULL 'Itm_Name', Qty FROM DB_ItmtoAmr WHERE Amr_ID=0;

-- method #54 ᜋ
SELECT A.Amr_ID AS Amr_ID, Amr_Name, BorG, MorF, Rare, Part, Slot, Def, MaxDef, Res_Fire, Res_Water, Res_Thunder, Res_Ice, Res_Dragon FROM (SELECT Amr_ID, BorG, MorF, Rare, Part, Slot, Def, MaxDef, Price , Res_Fire, Res_Water, Res_Thunder, Res_Ice, Res_Dragon FROM DB_Amr WHERE Amr_ID = 0) AS A, (SELECT Amr_ID, Amr_Name_{lang} AS Amr_Name FROM ID_Amr_Name) AS B WHERE A.Amr_ID = B.Amr_ID ORDER BY A.Amr_ID;

-- method #56 ᜊ
SELECT A.Qst_ID AS Qst_ID, QstIcon, QstTalk, Qst_Lv, A.Qst_Type_ID AS Qst_Type_ID, Qst_Type, Qst_Name, Qst_Key, A.Loc_ID AS Loc_ID, Loc_Name, Time, Fee, Qst_Goal, Reward, HRP, Qst_Goal2, Reward2, HRP2, Mon1_ID, Mon2_ID, Mon3_ID, Mon4_ID, Mon5_ID, Mon6_ID, Mon7_ID, Mon8_ID FROM (SELECT * FROM DB_Qst) AS A, (SELECT Qst_Lv_ID, Qst_Lv_{lang} AS Qst_LV FROM ID_Qst_Lv) AS B, (SELECT Qst_ID, Qst_Name_{lang} AS Qst_Name FROM ID_Qst_Name) AS C, (SELECT Qst_Key_ID, Qst_Key_{lang} AS Qst_Key FROM ID_Qst_Key) AS D, (SELECT Qst_Type_ID, Qst_Type_{lang} AS Qst_Type FROM ID_Qst_Type) AS E, (SELECT Loc_ID, Loc_Name_{lang} AS Loc_Name FROM ID_Loc_Name) AS F, (SELECT Qst_ID, Qst_Goal_{lang} AS Qst_Goal FROM ID_Qst_Goal) AS G, (SELECT Qst_ID, Qst_Goal2_{lang} AS Qst_Goal2 FROM ID_Qst_Goal2) AS H WHERE A.Qst_Lv_ID = B.Qst_Lv_ID AND A.Qst_ID = C.Qst_ID AND A.Qst_Key_ID = D.Qst_Key_ID AND A.Qst_Type_ID = E.Qst_Type_ID AND A.Loc_ID = F.Loc_ID AND A.Qst_ID = G.Qst_ID AND A.Qst_ID = H.Qst_ID ORDER BY A.Qst_ID;

-- method #58 ᜋ
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty, Pct FROM (SELECT ID, Itm_ID, Qty, Pct FROM DB_ItmtoQst WHERE Qst_ID = {arg0} AND Type = 'A') AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY ID;
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty, Pct FROM (SELECT ID, Itm_ID, Qty, Pct FROM DB_ItmtoQst WHERE Qst_ID = {arg0} AND Type = 'B') AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY ID;
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty, Pct FROM (SELECT ID, Itm_ID, Qty, Pct FROM DB_ItmtoQst WHERE Qst_ID = {arg0} AND Type = 'C') AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY ID;
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty, Pct FROM (SELECT ID, Itm_ID, Qty, Pct FROM DB_ItmtoQst WHERE Qst_ID = {arg0} AND Type = 'D') AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY ID;

-- method #59 ᜉ
SELECT A.Wpn_ID AS Wpn_ID, Wpn_Type_ID, Wpn_Name, Child, Rare, Atk, SpAtk1_ID, SpAtk1_Pt, SpAtk2_ID, SpAtk2_Pt, NULL 'SpAtk_Name', Affinity, Def, Slot, GLShotType_Name, AxePhial_Name, HHNote1_ID, HHNote2_ID, HHNote3_ID, ISKinsectType_Name, GunReloadSpd_Name, GunRecoil_Name, GunSteadiness_Name, BowShot_Name, BowShotType1_Name, BowShotType2_Name, BowShotType3_Name, BowShotType4_Name, ProPx, LvUpPx, Sharp AS Sharp2, NULL 'Sharp0', NULL 'Sharp1', SharpP1 FROM (SELECT * FROM DB_Wpn) AS A, (SELECT Wpn_ID, Wpn_Name_{lang} AS Wpn_Name FROM ID_Wpn_Name) AS B, (SELECT Wpn_ShotType_ID, Wpn_ShotType_{lang} AS GLShotType_Name FROM ID_Wpn_ShotType) AS C, (SELECT Wpn_AxePhial_ID, Wpn_AxePhial_{lang} AS AxePhial_Name FROM ID_Wpn_AxePhial) AS D, (SELECT Wpn_ISKinsectType_ID, Wpn_ISKinsectType_{lang} AS ISKinsectType_Name FROM ID_Wpn_ISKinsectType) AS M, (SELECT Wpn_GunReloadSpd_ID, Wpn_GunReloadSpd_{lang} AS GunReloadSpd_Name FROM ID_Wpn_GunReloadSpd) AS E, (SELECT Wpn_GunRecoil_ID, Wpn_GunRecoil_{lang} AS GunRecoil_Name FROM ID_Wpn_GunRecoil) AS F, (SELECT Wpn_GunSteadiness_ID, Wpn_GunSteadiness_{lang} AS GunSteadiness_Name FROM ID_Wpn_GunSteadiness) AS G, (SELECT Wpn_BowShot_ID, Wpn_BowShot_{lang} AS BowShot_Name FROM ID_Wpn_BowShot) AS H, (SELECT Wpn_ShotType_ID, Wpn_ShotType_{lang} AS BowShotType1_Name FROM ID_Wpn_ShotType) AS I, (SELECT Wpn_ShotType_ID, Wpn_ShotType_{lang} AS BowShotType2_Name FROM ID_Wpn_ShotType) AS J, (SELECT Wpn_ShotType_ID, Wpn_ShotType_{lang} AS BowShotType3_Name FROM ID_Wpn_ShotType) AS K, (SELECT Wpn_ShotType_ID, Wpn_ShotType_{lang} AS BowShotType4_Name FROM ID_Wpn_ShotType) AS L WHERE A.Wpn_ID = B.Wpn_ID AND A.GLShotType_ID = C.Wpn_ShotType_ID AND A.AxePhial_ID = D.Wpn_AxePhial_ID AND A.ISKinsectType_ID = M.Wpn_ISKinsectType_ID AND A.GunReloadSpd_ID = E.Wpn_GunReloadSpd_ID AND A.GunRecoil_ID = F.Wpn_GunRecoil_ID AND A.GunSteadiness_ID = G.Wpn_GunSteadiness_ID AND A.BowShot_ID = H.Wpn_BowShot_ID AND A.BowShotType1_ID = I.Wpn_ShotType_ID AND A.BowShotType2_ID = J.Wpn_ShotType_ID AND A.BowShotType3_ID = K.Wpn_ShotType_ID AND A.BowShotType4_ID = L.Wpn_ShotType_ID ORDER BY A.Wpn_ID;

-- method #61 ᜊ
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty FROM (SELECT ID, Itm_ID, Qty FROM DB_ItmtoWpn WHERE Wpn_ID = {arg0} AND Type = 'P') AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY ID;
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty FROM (SELECT ID, Itm_ID, Qty FROM DB_ItmtoWpn WHERE Wpn_ID = {arg0} AND Type = 'U') AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY ID;

-- method #62 ᜉ
SELECT A.Itm_ID AS Itm_ID, Itm_Name, LoadQty, LoadQtyP, Max, SpFireQty, RapidFireGap_Name FROM (SELECT * FROM DB_Wpn_Gun WHERE Wpn_ID = {arg0} AND (LoadQty > 0 OR LoadQtyP > 0) ) AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS B, (SELECT Wpn_RapidFireGap_ID, Wpn_RapidFireGap_{lang} AS RapidFireGap_Name FROM ID_Wpn_RapidFireGap) AS C WHERE A.Itm_ID = B.Itm_ID AND A.RapidFireGap_ID = C.Wpn_RapidFireGap_ID ORDER BY ID;

-- method #63 ᜈ
SELECT A.HHSong_ID AS HHSong_ID, RecitalEffect_Name, Note1_ID, Note2_ID, Note3_ID, Note4_ID FROM (SELECT HHSong_ID FROM DB_HHSongtoWpn WHERE Wpn_ID = {arg0}) AS A, (SELECT HHSong_ID, RecitalEffect_ID, Note1_ID, Note2_ID, Note3_ID, Note4_ID FROM DB_HHSong) AS B, (SELECT Wpn_RecitalEffect_ID, Wpn_RecitalEffect_{lang} AS RecitalEffect_Name FROM ID_Wpn_RecitalEffect) AS C WHERE A.HHSong_ID = B.HHSong_ID AND B.RecitalEffect_ID = C.Wpn_RecitalEffect_ID;

-- method #64 ᜈ
SELECT HHSong_ID, HHSongRank_ID, Note1_ID, Note2_ID, Note3_ID, Note4_ID, RecitalEffect_Name, Duration, Duration_M, RecitalEffect2_Name, Reload, Reload_M, Category1_ID, Category2_ID FROM (SELECT HHSong_ID, HHSongRank_ID, Note1_ID, Note2_ID, Note3_ID, Note4_ID, RecitalEffect_ID, Duration, Duration_M, RecitalEffect2_ID, Reload, Reload_M, Category1_ID, Category2_ID FROM DB_HHSong) AS A, (SELECT Wpn_RecitalEffect_ID, Wpn_RecitalEffect_{lang} AS RecitalEffect_Name FROM ID_Wpn_RecitalEffect) AS B, (SELECT Wpn_RecitalEffect_ID, Wpn_RecitalEffect_{lang} AS RecitalEffect2_Name FROM ID_Wpn_RecitalEffect) AS C WHERE A.RecitalEffect_ID = B.Wpn_RecitalEffect_ID AND A.RecitalEffect2_ID = C.Wpn_RecitalEffect_ID ORDER BY A.HHSong_ID;

-- method #66 ᜇ
SELECT A.Wpn_ID AS Wpn_ID, Wpn_Name, HHNote1_ID, HHNote2_ID, HHNote3_ID, Wpn_Type_ID, Rare FROM (SELECT Wpn_ID FROM DB_HHSongtoWpn WHERE HHSong_ID ={arg0}) AS A, (SELECT Wpn_ID, HHNote1_ID, HHNote2_ID, HHNote3_ID, Wpn_Type_ID, Rare FROM DB_Wpn) AS B, (SELECT Wpn_ID, Wpn_Name_{lang} AS Wpn_Name FROM ID_Wpn_Name) AS C WHERE A.Wpn_ID = B.Wpn_ID AND A.Wpn_ID = C.Wpn_ID ORDER BY A.Wpn_ID;

-- method #67 ᜇ
SELECT A.Hfh_ID AS Hfh_ID, Lv_Name, Hfh_Name, A.Loc_ID AS Loc_ID, Loc_Name, Succ, BigSucc, Fee, FeeMargin, Mon1_ID, Mon2_ID FROM (SELECT Hfh_ID, Lv_ID, Loc_ID, Succ, BigSucc, Fee, FeeMargin, Mon1_ID, Mon2_ID FROM DB_Hfh) AS A, (SELECT Qst_Lv_ID, Qst_Lv_{lang} AS Lv_Name FROM ID_Qst_Lv) AS B, (SELECT Hfh_ID, Hfh_Name_{lang} AS Hfh_Name FROM ID_Hfh_Name) AS C, (SELECT Loc_ID, Loc_Name_{lang} AS Loc_Name FROM ID_Loc_Name) AS D WHERE A.Lv_ID = B.Qst_Lv_ID AND A.Hfh_ID = C.Hfh_ID AND A.Loc_ID = D.Loc_ID ORDER BY A.Hfh_ID;

-- method #69 ᜆ
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty, Pct FROM (SELECT ID, Itm_ID, Qty, Pct FROM DB_ItmtoHfh WHERE Hfh_ID = {arg0} AND Type ='A') AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY ID;
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty, Pct FROM (SELECT ID, Itm_ID, Qty, Pct FROM DB_ItmtoHfh WHERE Hfh_ID = {arg0} AND Type ='B') AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY ID;
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty, Pct FROM (SELECT ID, Itm_ID, Qty, Pct FROM DB_ItmtoHfh WHERE Hfh_ID = {arg0} AND Type ='C') AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY ID;

-- method #70 ᜆ
SELECT A.Ara_ID AS Ara_ID, QstIcon, Ara_Name, A.Loc_ID AS Loc_ID, Loc_Name, Reward, Player, TimeS, TimeA, TimeB, Mon1_ID, Mon2_ID, Mon3_ID, Mon4_ID, Mon5_ID FROM (SELECT * FROM DB_Ara) AS A, (SELECT Ara_ID, Ara_Name_{lang} AS Ara_Name FROM ID_Ara_Name) AS B, (SELECT Loc_ID, Loc_Name_{lang} AS Loc_Name FROM ID_Loc_Name) AS C WHERE A.Ara_ID = B.Ara_ID AND A.Loc_ID = C.Loc_ID ORDER BY A.Ara_ID;

-- method #71 ᜅ
SELECT A.Wpn_ID AS Wpn_ID, Rare, Wpn_Type_ID, Wpn_Name FROM (SELECT ID, Wpn_ID FROM DB_Ara_Wpn WHERE Ara_ID = {arg0} AND Type = 'A') AS A, (SELECT PeliWpn_ID, PeliWpn_Name_{lang} AS Wpn_Name FROM ID_PeliWpn_Name) AS B, (SELECT PeliWpn_ID, Rare, Part AS Wpn_Type_ID FROM DB_PeliWpn) AS C WHERE A.Wpn_ID = B.PeliWpn_ID AND A.Wpn_ID = C.PeliWpn_ID ORDER BY ID;
SELECT A.Wpn_ID AS Wpn_ID, Rare, Wpn_Type_ID, Wpn_Name FROM (SELECT ID, Wpn_ID FROM DB_Ara_Wpn WHERE Ara_ID = {arg0} AND Type = 'B') AS A, (SELECT PeliWpn_ID, PeliWpn_Name_{lang} AS Wpn_Name FROM ID_PeliWpn_Name) AS B, (SELECT PeliWpn_ID, Rare, Part AS Wpn_Type_ID FROM DB_PeliWpn) AS C WHERE A.Wpn_ID = B.PeliWpn_ID AND A.Wpn_ID = C.PeliWpn_ID ORDER BY ID;
SELECT A.Wpn_ID AS Wpn_ID, Rare, Wpn_Type_ID, Wpn_Name FROM (SELECT ID, Wpn_ID FROM DB_Ara_Wpn WHERE Ara_ID = {arg0} AND Type = 'C') AS A, (SELECT PeliWpn_ID, PeliWpn_Name_{lang} AS Wpn_Name FROM ID_PeliWpn_Name) AS B, (SELECT PeliWpn_ID, Rare, Part AS Wpn_Type_ID FROM DB_PeliWpn) AS C WHERE A.Wpn_ID = B.PeliWpn_ID AND A.Wpn_ID = C.PeliWpn_ID ORDER BY ID;
SELECT A.Wpn_ID AS Wpn_ID, Rare, Wpn_Type_ID, Wpn_Name FROM (SELECT ID, Wpn_ID FROM DB_Ara_Wpn WHERE Ara_ID = {arg0} AND Type = 'D') AS A, (SELECT PeliWpn_ID, PeliWpn_Name_{lang} AS Wpn_Name FROM ID_PeliWpn_Name) AS B, (SELECT PeliWpn_ID, Rare, Part AS Wpn_Type_ID FROM DB_PeliWpn) AS C WHERE A.Wpn_ID = B.PeliWpn_ID AND A.Wpn_ID = C.PeliWpn_ID ORDER BY ID;
SELECT A.Wpn_ID AS Wpn_ID, Rare, Wpn_Type_ID, Wpn_Name FROM (SELECT ID, Wpn_ID FROM DB_Ara_Wpn WHERE Ara_ID = {arg0} AND Type = 'E') AS A, (SELECT PeliWpn_ID, PeliWpn_Name_{lang} AS Wpn_Name FROM ID_PeliWpn_Name) AS B, (SELECT PeliWpn_ID, Rare, Part AS Wpn_Type_ID FROM DB_PeliWpn) AS C WHERE A.Wpn_ID = B.PeliWpn_ID AND A.Wpn_ID = C.PeliWpn_ID ORDER BY ID;
SELECT A.Wpn_ID AS Wpn_ID, Rare, Wpn_Type_ID, Wpn_Name FROM (SELECT ID, Wpn_ID FROM DB_Ara_Wpn WHERE Ara_ID = {arg0} AND Type = 'A') AS A, (SELECT Wpn_ID, Wpn_Name_{lang} AS Wpn_Name FROM ID_Wpn_Name) AS B, (SELECT Wpn_ID, Rare, Wpn_Type_ID FROM DB_Wpn) AS C WHERE A.Wpn_ID = B.Wpn_ID AND A.Wpn_ID = C.Wpn_ID ORDER BY ID;
SELECT A.Wpn_ID AS Wpn_ID, Rare, Wpn_Type_ID, Wpn_Name FROM (SELECT ID, Wpn_ID FROM DB_Ara_Wpn WHERE Ara_ID = {arg0} AND Type = 'B') AS A, (SELECT Wpn_ID, Wpn_Name_{lang} AS Wpn_Name FROM ID_Wpn_Name) AS B, (SELECT Wpn_ID, Rare, Wpn_Type_ID FROM DB_Wpn) AS C WHERE A.Wpn_ID = B.Wpn_ID AND A.Wpn_ID = C.Wpn_ID ORDER BY ID;
SELECT A.Wpn_ID AS Wpn_ID, Rare, Wpn_Type_ID, Wpn_Name FROM (SELECT ID, Wpn_ID FROM DB_Ara_Wpn WHERE Ara_ID = {arg0} AND Type = 'C') AS A, (SELECT Wpn_ID, Wpn_Name_{lang} AS Wpn_Name FROM ID_Wpn_Name) AS B, (SELECT Wpn_ID, Rare, Wpn_Type_ID FROM DB_Wpn) AS C WHERE A.Wpn_ID = B.Wpn_ID AND A.Wpn_ID = C.Wpn_ID ORDER BY ID;
SELECT A.Wpn_ID AS Wpn_ID, Rare, Wpn_Type_ID, Wpn_Name FROM (SELECT ID, Wpn_ID FROM DB_Ara_Wpn WHERE Ara_ID = {arg0} AND Type = 'D') AS A, (SELECT Wpn_ID, Wpn_Name_{lang} AS Wpn_Name FROM ID_Wpn_Name) AS B, (SELECT Wpn_ID, Rare, Wpn_Type_ID FROM DB_Wpn) AS C WHERE A.Wpn_ID = B.Wpn_ID AND A.Wpn_ID = C.Wpn_ID ORDER BY ID;
SELECT A.Wpn_ID AS Wpn_ID, Rare, Wpn_Type_ID, Wpn_Name FROM (SELECT ID, Wpn_ID FROM DB_Ara_Wpn WHERE Ara_ID = {arg0} AND Type = 'E') AS A, (SELECT Wpn_ID, Wpn_Name_{lang} AS Wpn_Name FROM ID_Wpn_Name) AS B, (SELECT Wpn_ID, Rare, Wpn_Type_ID FROM DB_Wpn) AS C WHERE A.Wpn_ID = B.Wpn_ID AND A.Wpn_ID = C.Wpn_ID ORDER BY ID;

-- method #72 ᜄ
SELECT A.Amr_ID AS Amr_ID, Rare, Part, Amr_Name FROM (SELECT ID, Amr_ID FROM DB_Ara_Amr WHERE Ara_ID = {arg0} AND Type = 'A') AS A, (SELECT PeliAmr_ID, PeliAmr_Name_{lang} AS Amr_Name FROM ID_PeliAmr_Name) AS B, (SELECT PeliAmr_ID, Rare, Part FROM DB_PeliAmr) AS C WHERE A.Amr_ID = B.PeliAmr_ID AND A.Amr_ID = C.PeliAmr_ID ORDER BY ID;
SELECT A.Amr_ID AS Amr_ID, Rare, Part, Amr_Name FROM (SELECT ID, Amr_ID FROM DB_Ara_Amr WHERE Ara_ID = {arg0} AND Type = 'B') AS A, (SELECT PeliAmr_ID, PeliAmr_Name_{lang} AS Amr_Name FROM ID_PeliAmr_Name) AS B, (SELECT PeliAmr_ID, Rare, Part FROM DB_PeliAmr) AS C WHERE A.Amr_ID = B.PeliAmr_ID AND A.Amr_ID = C.PeliAmr_ID ORDER BY ID;
SELECT A.Amr_ID AS Amr_ID, Rare, Part, Amr_Name FROM (SELECT ID, Amr_ID FROM DB_Ara_Amr WHERE Ara_ID = {arg0} AND Type = 'C') AS A, (SELECT PeliAmr_ID, PeliAmr_Name_{lang} AS Amr_Name FROM ID_PeliAmr_Name) AS B, (SELECT PeliAmr_ID, Rare, Part FROM DB_PeliAmr) AS C WHERE A.Amr_ID = B.PeliAmr_ID AND A.Amr_ID = C.PeliAmr_ID ORDER BY ID;
SELECT A.Amr_ID AS Amr_ID, Rare, Part, Amr_Name FROM (SELECT ID, Amr_ID FROM DB_Ara_Amr WHERE Ara_ID = {arg0} AND Type = 'D') AS A, (SELECT PeliAmr_ID, PeliAmr_Name_{lang} AS Amr_Name FROM ID_PeliAmr_Name) AS B, (SELECT PeliAmr_ID, Rare, Part FROM DB_PeliAmr) AS C WHERE A.Amr_ID = B.PeliAmr_ID AND A.Amr_ID = C.PeliAmr_ID ORDER BY ID;
SELECT A.Amr_ID AS Amr_ID, Rare, Part, Amr_Name FROM (SELECT ID, Amr_ID FROM DB_Ara_Amr WHERE Ara_ID = {arg0} AND Type = 'E') AS A, (SELECT PeliAmr_ID, PeliAmr_Name_{lang} AS Amr_Name FROM ID_PeliAmr_Name) AS B, (SELECT PeliAmr_ID, Rare, Part FROM DB_PeliAmr) AS C WHERE A.Amr_ID = B.PeliAmr_ID AND A.Amr_ID = C.PeliAmr_ID ORDER BY ID;
SELECT A.Amr_ID AS Amr_ID, Rare, Part, Amr_Name FROM (SELECT ID, Amr_ID FROM DB_Ara_Amr WHERE Ara_ID = {arg0} AND Type = 'A') AS A, (SELECT Amr_ID, Amr_Name_{lang} AS Amr_Name FROM ID_Amr_Name) AS B, (SELECT Amr_ID, Rare, Part FROM DB_Amr) AS C WHERE A.Amr_ID = B.Amr_ID AND A.Amr_ID = C.Amr_ID ORDER BY ID;
SELECT A.Amr_ID AS Amr_ID, Rare, Part, Amr_Name FROM (SELECT ID, Amr_ID FROM DB_Ara_Amr WHERE Ara_ID = {arg0} AND Type = 'B') AS A, (SELECT Amr_ID, Amr_Name_{lang} AS Amr_Name FROM ID_Amr_Name) AS B, (SELECT Amr_ID, Rare, Part FROM DB_Amr) AS C WHERE A.Amr_ID = B.Amr_ID AND A.Amr_ID = C.Amr_ID ORDER BY ID;
SELECT A.Amr_ID AS Amr_ID, Rare, Part, Amr_Name FROM (SELECT ID, Amr_ID FROM DB_Ara_Amr WHERE Ara_ID = {arg0} AND Type = 'C') AS A, (SELECT Amr_ID, Amr_Name_{lang} AS Amr_Name FROM ID_Amr_Name) AS B, (SELECT Amr_ID, Rare, Part FROM DB_Amr) AS C WHERE A.Amr_ID = B.Amr_ID AND A.Amr_ID = C.Amr_ID ORDER BY ID;
SELECT A.Amr_ID AS Amr_ID, Rare, Part, Amr_Name FROM (SELECT ID, Amr_ID FROM DB_Ara_Amr WHERE Ara_ID = {arg0} AND Type = 'D') AS A, (SELECT Amr_ID, Amr_Name_{lang} AS Amr_Name FROM ID_Amr_Name) AS B, (SELECT Amr_ID, Rare, Part FROM DB_Amr) AS C WHERE A.Amr_ID = B.Amr_ID AND A.Amr_ID = C.Amr_ID ORDER BY ID;
SELECT A.Amr_ID AS Amr_ID, Rare, Part, Amr_Name FROM (SELECT ID, Amr_ID FROM DB_Ara_Amr WHERE Ara_ID = {arg0} AND Type = 'E') AS A, (SELECT Amr_ID, Amr_Name_{lang} AS Amr_Name FROM ID_Amr_Name) AS B, (SELECT Amr_ID, Rare, Part FROM DB_Amr) AS C WHERE A.Amr_ID = B.Amr_ID AND A.Amr_ID = C.Amr_ID ORDER BY ID;

-- method #73 ᜃ
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty, Pct FROM (SELECT ID, Itm_ID, Qty, Pct FROM DB_Ara_Itm WHERE Ara_ID = {arg0}) AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY ID;
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty FROM (SELECT ID, Itm_ID, Qty FROM DB_Ara_ItmBox WHERE Ara_ID = {arg0} AND Type = 'A') AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY ID;
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty FROM (SELECT ID, Itm_ID, Qty FROM DB_Ara_ItmBox WHERE Ara_ID = {arg0} AND Type = 'B') AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY ID;
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty FROM (SELECT ID, Itm_ID, Qty FROM DB_Ara_ItmBox WHERE Ara_ID = {arg0} AND Type = 'C') AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY ID;
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty FROM (SELECT ID, Itm_ID, Qty FROM DB_Ara_ItmBox WHERE Ara_ID = {arg0} AND Type = 'D') AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY ID;
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty FROM (SELECT ID, Itm_ID, Qty FROM DB_Ara_ItmBox WHERE Ara_ID = {arg0} AND Type = 'E') AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY ID;

-- method #74 ᜅ
SELECT A.Skl_ID AS Skl_ID, Skl_Name, A.SklTree_ID AS SklTree_ID, SklTree_Name, Pt FROM (SELECT Skl_ID, SklTree_ID, Pt FROM DB_Skl WHERE Pt >= 10) AS A, (SELECT Skl_ID, Skl_Name_{lang} AS Skl_Name FROM ID_Skl_Name) AS B, (SELECT SklTree_ID, SklTree_Name_{lang} AS SklTree_Name FROM ID_SklTree_Name) AS C WHERE A.Skl_ID = B.Skl_ID AND A.SklTree_ID = C.SklTree_ID;

-- method #76 ᜄ
SELECT A.Skl_ID AS Skl_ID, Skl_Name, A.SklTree_ID AS SklTree_ID, SklTree_Name, Pt FROM (SELECT Skl_ID, SklTree_ID, Pt FROM DB_Skl WHERE Skl_ID = 0) AS A, (SELECT Skl_ID, Skl_Name_{lang} AS Skl_Name FROM ID_Skl_Name) AS B, (SELECT SklTree_ID, SklTree_Name_{lang} AS SklTree_Name FROM ID_SklTree_Name) AS C WHERE A.Skl_ID = B.Skl_ID AND A.SklTree_ID = C.SklTree_ID;

-- method #78 ᜃ
SELECT A.Amr_ID AS Amr_ID, Amr_Name, Rare, Part, NULL 'Sort' FROM (SELECT Amr_ID, Rare, Part FROM DB_Amr) AS A, (SELECT Amr_ID, Amr_Name_{lang} AS Amr_Name FROM ID_Amr_Name) AS B WHERE A.Amr_ID = B.Amr_ID ORDER BY A.Amr_ID;

-- method #79 ᜂ
SELECT Jew_ID, A.Itm_ID AS Itm_ID, Jew_Name, NULL 'Sort' FROM (SELECT Jew_ID, Itm_ID FROM DB_Jew) AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Jew_Name FROM ID_Itm_Name) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY A.Jew_ID;

-- method #80 ᜂ
SELECT ExtractSkill_Name FROM (SELECT ID, ISKinsect_ExtractSkill_ID FROM DB_ISKinsectExtractSkill WHERE ISKinsect_ID = {arg0}) AS A, (SELECT ISKinsect_ExtractSkill_ID, ISKinsect_ExtractSkill_{lang} AS ExtractSkill_Name FROM ID_ISKinsect_ExtractSkill) AS B WHERE A.ISKinsect_ExtractSkill_ID = B.ISKinsect_ExtractSkill_ID ORDER BY ID;

-- method #81 ᜁ
SELECT BugSkill_Name FROM (SELECT ID, ISKinsect_BugSkill_ID FROM DB_ISKinsectBugSkill WHERE ISKinsect_ID = {arg0}) AS A, (SELECT ISKinsect_BugSkill_ID, ISKinsect_BugSkill_{lang} AS BugSkill_Name FROM ID_ISKinsect_BugSkill) AS B WHERE A.ISKinsect_BugSkill_ID = B.ISKinsect_BugSkill_ID ORDER BY ID;

-- method #82 ᜀ
SELECT A.Itm_ID AS Itm_ID, Itm_Name, Qty FROM (SELECT ID, Itm_ID, Qty FROM DB_ItmtoISKinsect WHERE ISKinsect_ID = {arg0}) AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS B WHERE A.Itm_ID = B.Itm_ID ORDER BY ID;

-- method #83 ᜁ
SELECT PeliTeam_ID, Zone, Icon, Rank, A.Itm_ID AS Itm_ID, Itm_Name, Qty, Pct FROM (SELECT * FROM DB_ItmtoPeliTeam) AS A, (SELECT Rank_ID, Rank_{lang} AS Rank FROM ID_Rank) AS B, (SELECT PeliTeam_Zone_ID, PeliTeam_Zone_{lang} AS Zone FROM ID_PeliTeam_Zone) AS C, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS D WHERE A.Rank_ID = B.Rank_ID AND A.Zone_ID = C.PeliTeam_Zone_ID AND A.Itm_ID = D.Itm_ID;

-- method #85 ᜀ
SELECT A.Wpn_ID AS Wpn_ID, Wpn_Name, Wpn_Type_ID, Rare, A01_1_Qty, A01_2_Qty, A01_3_Qty, A02_1_Qty, A02_2_Qty, A02_3_Qty , A03_1_Qty, A03_2_Qty, A03_3_Qty, A04_1_Qty, A04_2_Qty, A04_3_Qty, A05_1_Qty, A05_2_Qty, A05_3_Qty , A06_1_Qty, A07_1_Qty, A08_1_Qty, A09_1_Qty, A10_1_Qty, A11_1_Qty, A11_2_Qty, A12_1_Qty, A12_2_Qty , A13_1_Qty, A13_2_Qty, A14_1_Qty, A14_2_Qty, A15_1_Qty, A15_2_Qty, A16_1_Qty, A17_1_Qty , A01_1_Default, A01_2_Default, A01_3_Default, A02_1_Default, A02_2_Default, A02_3_Default , A03_1_Default, A03_2_Default, A03_3_Default, A04_1_Default, A04_2_Default, A04_3_Default , A05_1_Default, A05_2_Default, A05_3_Default, A06_1_Default, A07_1_Default, A08_1_Default , A09_1_Default, A10_1_Default, A11_1_Default, A11_2_Default, A12_1_Default, A12_2_Default , A13_1_Default, A13_2_Default, A14_1_Default, A14_2_Default, A15_1_Default, A15_2_Default , A16_1_Default, A17_1_Default , A01_1_SpQty, A01_2_SpQty, A01_3_SpQty, A02_1_SpQty, A02_2_SpQty, A02_3_SpQty , A03_1_SpQty, A03_2_SpQty, A03_3_SpQty, A04_1_SpQty, A04_2_SpQty, A04_3_SpQty , A05_1_SpQty, A05_2_SpQty, A05_3_SpQty, A06_1_SpQty, A07_1_SpQty, A08_1_SpQty , A09_1_SpQty, A10_1_SpQty, A11_1_SpQty, A11_2_SpQty, A12_1_SpQty, A12_2_SpQty , A13_1_SpQty, A13_2_SpQty, A14_1_SpQty, A14_2_SpQty, A15_1_SpQty, A15_2_SpQty , A16_1_SpQty, A17_1_SpQty , A18_1_Qty, A19_1_Qty, A20_1_Qty, A20_2_Qty, A21_1_Qty, A21_2_Qty , A22_1_Qty, A22_2_Qty, A23_1_Qty, A23_2_Qty, A25_1_Qty, A25_2_Qty, A26_1_Qty, A26_2_Qty , A27_1_Qty, A06_2_Qty, A07_2_Qty, A08_2_Qty, A09_2_Qty, A10_2_Qty, A28_1_Qty, A28_2_Qty , A29_1_Qty, A29_2_Qty, A30_1_Qty, A30_2_Qty, A31_1_Qty, A31_2_Qty, A32_1_Qty, A32_2_Qty , A33_1_Qty, A33_2_Qty, A34_1_Qty, A35_1_Qty, A36_1_Qty, A37_1_Qty, A38_1_Qty, A39_1_Qty , A40_1_Qty, A41_1_Qty, A24_1_Qty , A18_1_SpQty, A19_1_SpQty, A20_1_SpQty, A20_2_SpQty, A21_1_SpQty, A21_2_SpQty , A22_1_SpQty, A22_2_SpQty, A23_1_SpQty, A23_2_SpQty, A25_1_SpQty, A25_2_SpQty , A26_1_SpQty, A26_2_SpQty, A27_1_SpQty, A06_2_SpQty, A07_2_SpQty, A08_2_SpQty , A09_2_SpQty, A10_2_SpQty, A28_1_SpQty, A28_2_SpQty, A29_1_SpQty, A29_2_SpQty , A30_1_SpQty, A30_2_SpQty, A31_1_SpQty, A31_2_SpQty, A32_1_SpQty, A32_2_SpQty , A33_1_SpQty, A33_2_SpQty, A34_1_SpQty, A35_1_SpQty, A36_1_SpQty, A37_1_SpQty , A38_1_SpQty, A39_1_SpQty, A40_1_SpQty, A41_1_SpQty, A24_1_SpQty FROM (SELECT * FROM DB_BGAmmo WHERE Wpn_ID = 0 ) AS A, (SELECT Wpn_ID, Wpn_Name_{lang} AS Wpn_Name FROM ID_Wpn_Name) AS B, (SELECT Wpn_ID, Wpn_Type_ID, Rare FROM DB_Wpn) AS C WHERE A.Wpn_ID = B.Wpn_ID AND A.Wpn_ID = C.Wpn_ID ORDER BY A.Wpn_ID;

-- method #88 ᜂ
SELECT ID_SklTree_Name.SklTree_ID AS system_id, Pt AS points FROM ID_SklTree_Name INNER JOIN DB_Skl ON ID_SklTree_Name.SklTree_ID = DB_skl.SklTree_ID WHERE system_id >= 0 ORDER BY system_id, points;;

-- method #89 ᜁ
SELECT Jew_ID as jewel_id, DB_Jew.Itm_ID,        Slot as slots,        SklTree1_ID as system_id_a, SklTree1_Pt as points_a,        SklTree2_ID as system_id_b, SklTree2_Pt as points_b FROM DB_Jew INNER JOIN ID_Itm_Name ON ID_Itm_Name.Itm_ID = DB_Jew.Itm_ID GROUP BY DB_Jew.Itm_ID ORDER BY jewel_id;

-- method #90 ᜀ
SELECT DB_Amr.Amr_ID as armor_id, Part as part,        Slot as slots, Rare as rare, BorG as weapon_type,        MorF as gender, Def as min_defense, MaxDef as max_defense,        Res_Fire as fire, Res_Thunder as thunder, Res_Dragon as dragon,        Res_Water as water, Res_Ice as ice,        SklTree_ID as system_id, Pt as points FROM DB_Amr INNER JOIN ID_Amr_Name ON ID_Amr_Name.Amr_ID = DB_Amr.Amr_ID INNER JOIN DB_SklTreetoAmr ON DB_SklTreetoAmr.Amr_ID = DB_Amr.Amr_ID WHERE armor_id > 0 ORDER BY armor_id;
