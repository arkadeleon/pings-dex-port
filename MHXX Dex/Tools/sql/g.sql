-- Class 'g' (1 queries)

-- method #8 ᜀ
SELECT A.PeliWpn_ID AS PeliWpn_ID, PeliWpn_Name, Part, Rare, PeliWpn_Type, Sharp_ID, SpAtk_ID, AtkD, AtkD_Affinity, AtkD_SpAtkPt, NULL 'AtkD_SpAtk', AtkI, AtkI_Affinity, AtkI_SpAtkPt, NULL 'AtkI_SpAtk', Def, Price FROM (SELECT * FROM DB_PeliWpn WHERE PeliWpn_ID > 0 AND Part <> 21 AND Part <> 22 ) AS A, (SELECT PeliWpn_Type_ID, PeliWpn_Type_{lang} AS PeliWpn_Type FROM ID_PeliWpn_Type) AS B, (SELECT PeliWpn_ID, PeliWpn_Name_{lang} AS PeliWpn_Name FROM ID_PeliWpn_Name;
