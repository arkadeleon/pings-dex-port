-- Class 'r' (3 queries)

-- method #4 ᜄ
SELECT A.Skl_ID AS Skl_ID, Skl_Name, A.SklTree_ID AS SklTree_ID, SklTree_Name, Pt FROM (SELECT Skl_ID, SklTree_ID, Pt FROM DB_Skl WHERE Pt >= 10) AS A, (SELECT Skl_ID, Skl_Name_{lang} AS Skl_Name FROM ID_Skl_Name) AS B, (SELECT SklTree_ID, SklTree_Name_{lang} AS SklTree_Name FROM ID_SklTree_Name) AS C WHERE A.Skl_ID = B.Skl_ID AND A.SklTree_ID = C.SklTree_ID;

-- method #9 ᜄ
SELECT A.Skl_ID AS Skl_ID, Skl_Name, A.SklTree_ID AS SklTree_ID, SklTree_Name, Pt FROM (SELECT Skl_ID, SklTree_ID, Pt FROM DB_Skl WHERE Skl_ID = 0 OR Skl_ID = {arg0}{loc4}) AS A, (SELECT Skl_ID, Skl_Name_{lang} AS Skl_Name FROM ID_Skl_Name) AS B, (SELECT SklTree_ID, SklTree_Name_{lang} AS SklTree_Name FROM ID_SklTree_Name) AS C WHERE A.Skl_ID = B.Skl_ID AND A.SklTree_ID = C.SklTree_ID ORDER BY A.Skl_ID;

-- method #10 ᜃ
{arg0}{arg0}{arg0}{arg0}{arg0}SELECT A.Skl_ID AS Skl_ID, Skl_Name, A.SklTree_ID AS SklTree_ID, SklTree_Name, Pt FROM (SELECT Skl_ID, SklTree_ID, Pt FROM DB_Skl WHERE Skl_ID = 0 OR Skl_ID = {arg0}{loc3}) AS A, (SELECT Skl_ID, Skl_Name_{lang} AS Skl_Name FROM ID_Skl_Name) AS B, (SELECT SklTree_ID, SklTree_Name_{lang} AS SklTree_Name FROM ID_SklTree_Name) AS C WHERE A.Skl_ID = B.Skl_ID AND A.SklTree_ID = C.SklTree_ID ORDER BY A.Skl_ID;
