-- Class 'u' (1 queries)

-- method #5 ᜁ
SELECT A.PeliAmr_ID AS PeliAmr_ID, PeliAmr_Name, Part, Rare, Def, Res_Fire, Res_Water, Res_Thunder, Res_Ice, Res_Dragon, Price FROM (SELECT * FROM DB_PeliAmr WHERE PeliAmr_ID > 0 AND Part <> 11 AND Part <> 12 ) AS A, (SELECT PeliAmr_ID, PeliAmr_Name_{lang} AS PeliAmr_Name FROM ID_PeliAmr_Name;
