-- Class 'e' (1 queries)

-- method #5 ᜁ
SELECT A.Skl_ID AS Skl_ID, Skl_Name, A.SklTree_ID AS SklTree_ID, SklTree_Name, Pt, Skl_Des FROM (SELECT Skl_ID, SklTree_ID, Pt FROM DB_Skl) AS A, (SELECT Skl_ID, Skl_Name_{lang} AS Skl_Name FROM ID_Skl_Name) AS B, (SELECT SklTree_ID, SklTree_Name_{lang} AS SklTree_Name FROM ID_SklTree_Name) AS C, (SELECT Skl_ID, Skl_Des_{lang} AS Skl_Des FROM ID_Skl_Des) AS D WHERE A.Skl_ID = B.Skl_ID AND A.SklTree_ID = C.SklTree_ID AND A.Skl_ID = D.Skl_ID;
