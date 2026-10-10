-- Class 'q' (1 queries)

-- method #8 ᜀ
SELECT A.Amr_ID AS Amr_ID, Amr_Name, BorG, MorF, Rare, Part, Slot, Def, MaxDef, Res_Fire, Res_Water, Res_Thunder, Res_Ice, Res_Dragon, Price FROM (SELECT Amr_ID, BorG, MorF, Rare, Part, Slot, Def, MaxDef, Price , Res_Fire, Res_Water, Res_Ice, Res_Thunder, Res_Dragon FROM DB_Amr WHERE Amr_ID > 0 AND BorG <> 1 AND BorG <> 2 AND BorG = null AND Part <> 1 AND Part <> 2 AND Part <> 3 AND Part <> 4 AND Part <> 5 AND MorF <> 1 AND MorF <> 2 AND MorF = null ) AS A, (SELECT Amr_ID, Amr_Name_{lang} AS Amr_Name FROM ID_Amr_Name;

-- Unstitched fragments: SELECT literals built on branches the linear pass
-- could not follow. Read the IL of the named method to assemble them.
-- [method #8 ᜀ] , (SELECT Amr_ID FROM (SELECT Amr_ID FROM DB_SklTreetoAmr WHERE Amr_ID>0
