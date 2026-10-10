-- Class 'x' (1 queries)

-- method #5 ᜂ
SELECT Cbo_ID, ItmC_ID, ItmC_Name, ItmA_ID, ItmA_Name, ItmB_ID, ItmB_Name, Succ, Qty FROM (SELECT Cbo_ID, ItmC_ID, ItmA_ID, ItmB_ID, Succ, Qty FROM DB_ItmtoCbo) AS A, (SELECT Itm_ID, Itm_Name_{lang} AS ItmC_Name FROM ID_Itm_Name) AS B, (SELECT Itm_ID, Itm_Name_{lang} AS ItmA_Name FROM ID_Itm_Name) AS C, (SELECT Itm_ID, Itm_Name_{lang} AS ItmB_Name FROM ID_Itm_Name) AS D WHERE A.ItmC_ID = B.Itm_ID AND A.ItmA_ID = C.Itm_ID AND A.ItmB_ID = D.Itm_ID;
