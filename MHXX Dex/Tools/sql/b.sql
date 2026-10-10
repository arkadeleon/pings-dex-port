-- Class 'b' (1 queries)

-- method #5 ᜁ
SELECT PeliTeam_ID, Zone, Icon, Rank, A.Itm_ID AS Itm_ID, Itm_Name, Qty, Pct FROM (SELECT * FROM DB_ItmtoPeliTeam WHERE PeliTeam_ID > 0 AND Icon <> 901 AND Icon <> 902 AND Icon <> 903 AND Icon <> 904 AND Icon <> 905 AND Icon <> 906 AND Icon <> 907 AND Icon <> 908 AND Icon <> 909 AND Icon <> 910 AND (Icon < 1 OR Icon > ) AND Zone_ID <> 1 AND Zone_ID <> 2 AND Zone_ID <> 3 AND Zone_ID <> 4 AND Zone_ID <> 5 AND Zone_ID <> 6 AND Rank_ID <> 1 AND Rank_ID <> 2 AND Rank_ID <> 3 ) AS A, (SELECT Rank_ID, Rank_{lang} AS Rank FROM ID_Rank) AS B, (SELECT PeliTeam_Zone_ID, PeliTeam_Zone_{lang} AS Zone FROM ID_PeliTeam_Zone) AS C, (SELECT Itm_ID, Itm_Name_{lang} AS Itm_Name FROM ID_Itm_Name;
