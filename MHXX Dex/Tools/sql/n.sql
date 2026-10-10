-- Class 'n' (1 queries)

-- method #6 ᜁ
)) AS A, (SELECT Wpn_RecitalEffect_ID, Wpn_RecitalEffect_{lang} AS RecitalEffect_Name FROM ID_Wpn_RecitalEffect ) AS B, (SELECT Wpn_RecitalEffect_ID, Wpn_RecitalEffect_{lang} AS RecitalEffect2_Name FROM ID_Wpn_RecitalEffect ) AS C WHERE A.RecitalEffect_ID = B.Wpn_RecitalEffect_ID AND A.RecitalEffect2_ID = C.Wpn_RecitalEffect_ID;

-- Unstitched fragments: SELECT literals built on branches the linear pass
-- could not follow. Read the IL of the named method to assemble them.
-- [method #6 ᜁ] SELECT HHSong_ID, HHSongRank_ID, Note1_ID, Note2_ID, Note3_ID, Note4_ID, RecitalEffect_Name, Duration, Duration_M, RecitalEffect2_Name, Reload, Reload_M, Category1_ID, Category2_ID FROM (SELECT HHSong_ID, HHSongRank_ID, Note1_ID, Note2_ID, Note3_ID, Note4_ID, RecitalEffect_ID, Duration, Duration_M, RecitalEffect2_ID, Reload, Reload_M, Category1_ID, Category2_ID FROM DB_HHSong WHERE HHSong_ID>0
