//
//  ArenaQuest.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import Foundation

/// An arena quest from `DB_Ara` (Grudge Matches, Event and XX Trials arena quests).
nonisolated struct ArenaQuest: RowDecodable, Identifiable, Hashable {
    let id: Int
    /// `QstIcon`: 1 is a hunter quest, 2 a Palico quest.
    let icon: Int
    let name: String
    let locationID: Location.ID
    let location: String
    let reward: Int
    let players: Int
    /// Clear times for the S, A and B ranks, such as "5:00".
    let timeS: String
    let timeA: String
    let timeB: String
    /// `Mon1_ID`…`Mon5_ID`, including −1 placeholders.
    let monsterIDs: [Int]

    var iconName: String {
        "QstIcon_\(icon)"
    }

    /// Palico quests take their gear sets from the Palico tables (`DB_PeliWpn`, `DB_PeliAmr`).
    var isPalico: Bool {
        icon == 2
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Ara_ID")
        icon = try row.int("QstIcon")
        name = try row.string("Ara_Name")
        locationID = try row.int("Loc_ID")
        location = try row.string("Loc_Name")
        reward = try row.int("Reward")
        players = try row.int("Player")
        timeS = try row.string("TimeS")
        timeA = try row.string("TimeA")
        timeB = try row.string("TimeB")
        var monsterIDs: [Int] = []
        for n in 1...5 {
            monsterIDs.append(try row.int("Mon\(n)_ID"))
        }
        self.monsterIDs = monsterIDs
    }

    /// Mirrors the Windows app's arena quest list query (form `h`).
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [ArenaQuest] {
        try await database.query(select(language) + " ORDER BY A.Ara_ID")
    }

    static func find(_ id: ArenaQuest.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> ArenaQuest? {
        try await database.queryFirst(select(language) + " WHERE A.Ara_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.Ara_ID, QstIcon, B.\(language.column(prefix: "Ara_Name_")) AS Ara_Name,
               A.Loc_ID, C.\(language.column(prefix: "Loc_Name_")) AS Loc_Name,
               Reward, Player, TimeS, TimeA, TimeB, Mon1_ID, Mon2_ID, Mon3_ID, Mon4_ID, Mon5_ID
        FROM DB_Ara AS A
        JOIN ID_Ara_Name AS B ON A.Ara_ID = B.Ara_ID
        JOIN ID_Loc_Name AS C ON A.Loc_ID = C.Loc_ID
        """
    }
}

/// One of an arena quest's five fixed gear sets (the `Type` column of `DB_Ara_Wpn`, `DB_Ara_Amr` and `DB_Ara_ItmBox`).
nonisolated enum ArenaGearSet: String, CaseIterable, Identifiable, Sendable {
    case a = "A"
    case b = "B"
    case c = "C"
    case d = "D"
    case e = "E"

    var id: String { rawValue }
}

/// A weapon or armor piece of an arena gear set, from the hunter or the Palico tables.
nonisolated struct ArenaEquipment: RowDecodable, Identifiable, Hashable {
    enum Kind: Sendable {
        case weapon
        case armor
    }

    /// The `DB_Ara_Wpn` / `DB_Ara_Amr` row.
    let id: Int
    let gearSet: String
    /// The weapon, armor, Palico weapon or Palico armor ID, depending on the quest and kind.
    let equipmentID: Int
    let name: String
    let rarity: Int
    /// The weapon class (`Wpn_Type_ID`) or armor part. Palico gear uses its `Part`: 21–22 for
    /// weapons and 11–12 for armor, which also pick its icon.
    let category: Int
    let iconName: String

    init(row: Row) throws(DatabaseError) {
        id = try row.int("ID")
        gearSet = try row.string("Type")
        equipmentID = try row.int("Equipment_ID")
        name = try row.string("Name")
        rarity = try row.int("Rare")
        category = try row.int("Category")
        iconName = String(format: "%@_%02d%02d", try row.string("IconPrefix"), category, rarity)
    }

    /// Every set's weapons or armor for a quest, ordered by `ID`.
    ///
    /// Mirrors form `h`'s per-set queries (`… WHERE Ara_ID = n AND Type = 'A' … ORDER BY ID`).
    /// The exe has a hunter and a Palico variant of each; the port picks one by `ArenaQuest.isPalico`.
    static func all(
        _ kind: Kind,
        for quest: ArenaQuest,
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [ArenaEquipment] {
        let (link, linkKey, table, key, category, iconPrefix) = switch (kind, quest.isPalico) {
        case (.weapon, false): ("DB_Ara_Wpn", "Wpn_ID", "Wpn", "Wpn_ID", "Wpn_Type_ID", "Wpn")
        case (.weapon, true): ("DB_Ara_Wpn", "Wpn_ID", "PeliWpn", "PeliWpn_ID", "Part", "Wpn")
        case (.armor, false): ("DB_Ara_Amr", "Amr_ID", "Amr", "Amr_ID", "Part", "Amr")
        case (.armor, true): ("DB_Ara_Amr", "Amr_ID", "PeliAmr", "PeliAmr_ID", "Part", "Amr")
        }
        return try await database.query("""
            SELECT A.ID, A.Type, A.\(linkKey) AS Equipment_ID, B.\(language.column(prefix: "\(table)_Name_")) AS Name,
                   C.Rare, C.\(category) AS Category, '\(iconPrefix)' AS IconPrefix
            FROM \(link) AS A
            JOIN ID_\(table)_Name AS B ON A.\(linkKey) = B.\(key)
            JOIN DB_\(table) AS C ON A.\(linkKey) = C.\(key)
            WHERE A.Ara_ID = ?
            ORDER BY A.ID
            """, [SQLValue(quest.id)])
    }
}

/// An item in an arena gear set's item box (`DB_Ara_ItmBox`).
nonisolated struct ArenaBoxItem: RowDecodable, Identifiable, Hashable {
    let id: Int
    let gearSet: String
    let itemID: Item.ID
    let itemName: String
    let quantity: Int

    var itemIconName: String {
        String(format: "Itm_%04d", itemID)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("ID")
        gearSet = try row.string("Type")
        itemID = try row.int("Itm_ID")
        itemName = try row.string("Itm_Name")
        quantity = try row.int("Qty")
    }

    /// Every set's item box for a quest, ordered by `ID` like form `h`'s per-set queries.
    static func all(for questID: ArenaQuest.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [ArenaBoxItem] {
        try await database.query("""
            SELECT A.ID, A.Type, A.Itm_ID, B.\(language.column(prefix: "Itm_Name_")) AS Itm_Name, Qty
            FROM DB_Ara_ItmBox AS A JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.Ara_ID = ?
            ORDER BY A.ID
            """, [SQLValue(questID)])
    }
}

/// An arena quest reward (`DB_Ara_Itm`).
nonisolated struct ArenaReward: RowDecodable, Identifiable, Hashable {
    let id: Int
    let itemID: Item.ID
    let itemName: String
    let quantity: Int
    /// 0–1.
    let chance: Double

    var itemIconName: String {
        String(format: "Itm_%04d", itemID)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("ID")
        itemID = try row.int("Itm_ID")
        itemName = try row.string("Itm_Name")
        quantity = try row.int("Qty")
        chance = try row.double("Pct")
    }

    /// Mirrors form `h`'s reward query.
    static func all(for questID: ArenaQuest.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [ArenaReward] {
        try await database.query("""
            SELECT A.ID, A.Itm_ID, B.\(language.column(prefix: "Itm_Name_")) AS Itm_Name, Qty, Pct
            FROM DB_Ara_Itm AS A JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.Ara_ID = ?
            ORDER BY A.ID
            """, [SQLValue(questID)])
    }
}
