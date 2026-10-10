-- Class 'j' (1 queries)

-- method #7 ᜀ
SELECT Jew_ID, A.Itm_ID AS Itm_ID, Jew_Name, Slot, Price, SklTree1_ID, SklTree1_Name, SklTree1_Pt, SklTree2_ID, SklTree2_Name, SklTree2_Pt FROM (SELECT Jew_ID, Itm_ID, Slot, Price, SklTree1_ID, SklTree1_Pt, SklTree2_ID, SklTree2_Pt FROM DB_Jew) AS A, (SELECT Itm_ID, Itm_Name_{lang} AS Jew_Name FROM ID_Itm_Name) AS B, (SELECT SklTree_ID, SklTree_Name_{lang} AS SklTree1_Name FROM ID_SklTree_Name) AS C, (SELECT SklTree_ID, SklTree_Name_{lang} AS SklTree2_Name FROM ID_SklTree_Name) AS D WHERE A.Itm_ID = B.Itm_ID AND A.SklTree1_ID = C.SklTree_ID AND A.SklTree2_ID = D.SklTree_ID;
