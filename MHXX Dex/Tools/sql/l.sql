-- Class 'l' (1 queries)

-- method #3 ᜃ
SELECT Vet_ID, ItmOut_ID, ItmOut_Name, ItmIn_ID, ItmIn_Name, Pct, A.Loc_ID AS Loc_ID, Loc_Name FROM (SELECT * FROM DB_ItmtoVet) AS A, (SELECT Itm_ID, Itm_Name_{lang} AS ItmOut_Name FROM ID_Itm_Name) AS B, (SELECT Itm_ID, Itm_Name_{lang} AS ItmIn_Name FROM ID_Itm_Name) AS C, (SELECT Loc_ID, Loc_Name_{lang} AS Loc_Name FROM ID_Loc_Name) AS D WHERE A.ItmOut_ID = B.Itm_ID AND A.ItmIn_ID = C.Itm_ID AND A.Loc_ID = D.Loc_ID;
