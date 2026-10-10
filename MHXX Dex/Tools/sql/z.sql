-- Class 'z' (1 queries)

-- method #6 ᜁ
) AS A, (SELECT Loc_Ara_ID, Loc_Ara_{lang} AS Loc_Ara FROM ID_Loc_Ara) AS B, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name) AS C WHERE A.Loc_Ara_ID = B.Loc_Ara_ID AND A.Itm_ID = C.Itm_ID AND Loc_ID = {arg0};

-- Unstitched fragments: SELECT literals built on branches the linear pass
-- could not follow. Read the IL of the named method to assemble them.
-- [method #6 ᜁ] SELECT Loc_Ara, A.Itm_ID AS Itm_ID, Itm_Name, Loc_GetType_ID FROM (SELECT ID, Loc_ID, Loc_Ara_ID, Itm_ID, Loc_GetType_ID, Rank_ID FROM DB_ItmtoLoc WHERE Loc_ID>0
