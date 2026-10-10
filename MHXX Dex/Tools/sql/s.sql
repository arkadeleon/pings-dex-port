-- Class 's' (1 queries)

-- method #6 ᜂ
))) AS A, (SELECT Qst_Lv_ID, Qst_Lv_{lang} AS Lv_Name FROM ID_Qst_Lv) AS B, (SELECT Hfh_ID, Hfh_Name_{lang} AS Hfh_Name FROM ID_Hfh_Name) AS C, (SELECT Loc_ID, Loc_Name_{lang} AS Loc_Name FROM ID_Loc_Name) AS D WHERE A.Lv_ID = B.Qst_Lv_ID AND A.Hfh_ID = C.Hfh_ID AND A.Loc_ID = D.Loc_ID;

-- Unstitched fragments: SELECT literals built on branches the linear pass
-- could not follow. Read the IL of the named method to assemble them.
-- [method #6 ᜂ] SELECT A.Hfh_ID AS Hfh_ID, Lv_Name, Hfh_Name, A.Loc_ID AS Loc_ID, Loc_Name, Succ, BigSucc, Fee, FeeMargin, Mon1_ID, Mon2_ID FROM (SELECT Hfh_ID, Lv_ID, Loc_ID, Succ, BigSucc, Fee, FeeMargin, Mon1_ID, Mon2_ID FROM DB_Hfh WHERE Hfh_ID>0
