-- Class 'c' (1 queries)

-- method #8 ᜁ
)) AS A, (SELECT Qst_Lv_ID, Qst_Lv_{lang} AS Qst_LV FROM ID_Qst_Lv) AS B, (SELECT Qst_ID, Qst_Name_{lang} AS Qst_Name FROM ID_Qst_Name ) AS C, (SELECT Qst_Key_ID, Qst_Key_{lang} AS Qst_Key FROM ID_Qst_Key) AS D, (SELECT Qst_Type_ID, Qst_Type_{lang} AS Qst_Type FROM ID_Qst_Type) AS E, (SELECT Loc_ID, Loc_Name_{lang} AS Loc_Name FROM ID_Loc_Name) AS F, (SELECT Qst_ID, Qst_Goal_{lang} AS Qst_Goal FROM ID_Qst_Goal) AS G, (SELECT Qst_ID, Qst_Goal2_{lang} AS Qst_Goal2 FROM ID_Qst_Goal2) AS H WHERE A.Qst_Lv_ID = B.Qst_Lv_ID AND A.Qst_ID = C.Qst_ID AND A.Qst_Key_ID = D.Qst_Key_ID AND A.Qst_Type_ID = E.Qst_Type_ID AND A.Loc_ID = F.Loc_ID AND A.Qst_ID = G.Qst_ID AND A.Qst_ID = H.Qst_ID;

-- Unstitched fragments: SELECT literals built on branches the linear pass
-- could not follow. Read the IL of the named method to assemble them.
-- [method #8 ᜁ] SELECT A.Qst_ID AS Qst_ID, QstIcon, QstTalk, Qst_Lv, A.Qst_Type_ID AS Qst_Type_ID, Qst_Type, Qst_Name, Qst_Key, A.Loc_ID AS Loc_ID, Loc_Name, Time, Fee, Qst_Goal, Reward, HRP, Qst_Goal2, Reward2, HRP2, Mon1_ID, Mon2_ID, Mon3_ID, Mon4_ID, Mon5_ID, Mon6_ID, Mon7_ID, Mon8_ID FROM (SELECT * FROM DB_Qst WHERE Qst_ID>0
