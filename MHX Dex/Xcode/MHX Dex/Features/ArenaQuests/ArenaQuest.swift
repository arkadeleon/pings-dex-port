//
//  ArenaQuest.swift
//  MHX Dex
//
//  Created by Leon Li on 2026/12/24.
//

import DexAppKit
import Foundation

/// An arena quest from `DB_Ara`.
struct ArenaQuest: RowDecodable, Hashable, Sendable {
    let id: Int
    /// `QstIcon`: 1 is a hunter quest, 2 a Palico quest.
    let boardIcon: Int
    let name: String
    let locationID: Int
    let location: String
    let reward: Int
    let players: Int
    let timeS: String
    let timeA: String
    let timeB: String
    let monsterIDs: [Int]

    var boardIconName: String {
        "QstIcon_\(boardIcon)"
    }

    var isPalico: Bool {
        boardIcon == 2
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Ara_ID")
        boardIcon = try row.int("QstIcon")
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
}

enum ArenaQuestQueries {
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [ArenaQuest] {
        try await database.fetch(ArenaQuest.self, select(language) + " ORDER BY A.Ara_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> ArenaQuest? {
        try await database.fetchFirst(ArenaQuest.self, select(language) + " WHERE A.Ara_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.Ara_ID, QstIcon, B.\(language.column("Ara_Name_")) AS Ara_Name, A.Loc_ID, C.\(language.column("Loc_Name_")) AS Loc_Name,
               Reward, Player, TimeS, TimeA, TimeB, Mon1_ID, Mon2_ID, Mon3_ID, Mon4_ID, Mon5_ID
        FROM DB_Ara AS A
        JOIN ID_Ara_Name AS B ON A.Ara_ID = B.Ara_ID
        JOIN ID_Loc_Name AS C ON A.Loc_ID = C.Loc_ID
        """
    }
}

/// One of an arena quest's five fixed gear sets.
enum ArenaGearSet: String, CaseIterable, Sendable {
    case a = "A"
    case b = "B"
    case c = "C"
    case d = "D"
    case e = "E"
}

/// A gear set's weapon, armor, and item box tables.
struct ArenaGear: Sendable {
    var weapons: [DetailRow] = []
    var armor: [DetailRow] = []
    var items: [DetailRow] = []

    var isEmpty: Bool {
        weapons.isEmpty && armor.isEmpty && items.isEmpty
    }
}

enum ArenaGearQueries {
    static let weaponColumns: [DetailColumn] = [.name("Weapon", title: String(localized: "Weapon", table: "Dex"), width: 160)]
    static let armorColumns: [DetailColumn] = [.name("Armor", title: String(localized: "Armor", table: "Dex"), width: 160)]
    static let itemColumns: [DetailColumn] = [
        .name("Item", title: String(localized: "Item Box"), width: 130),
        .number("Qty", title: String(localized: "Quantity", table: "Dex"), width: 36),
    ]

    static func all(for quest: ArenaQuest, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [ArenaGearSet : ArenaGear] {
        var gear: [ArenaGearSet : ArenaGear] = [:]
        for set in ArenaGearSet.allCases {
            gear[set] = ArenaGear(
                weapons: try await equipment(.weapon, set, quest, in: database, language: language),
                armor: try await equipment(.armor, set, quest, in: database, language: language),
                items: quest.isPalico ? [] : try await boxItems(set, quest.id, in: database, language: language)
            )
        }
        return gear
    }

    private enum Kind {
        case weapon
        case armor
    }

    private static func equipment(_ kind: Kind, _ set: ArenaGearSet, _ quest: ArenaQuest, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [DetailRow] {
        let (link, linkKey, table, key, category, iconPrefix, module): (String, String, String, String, String, String, Module) = switch (kind, quest.isPalico) {
        case (.weapon, false): ("DB_Ara_Wpn", "Wpn_ID", "Wpn", "Wpn_ID", "Wpn_Type_ID", "Wpn", .weapon)
        case (.weapon, true): ("DB_Ara_Wpn", "Wpn_ID", "PeliWpn", "PeliWpn_ID", "Part", "Wpn", .palicoWeapon)
        case (.armor, false): ("DB_Ara_Amr", "Amr_ID", "Amr", "Amr_ID", "Part", "Amr", .armor)
        case (.armor, true): ("DB_Ara_Amr", "Amr_ID", "PeliAmr", "PeliAmr_ID", "Part", "Amr", .palicoArmor)
        }
        return try await database.rows("""
            SELECT A.\(linkKey) AS Equipment_ID, B.\(language.column("\(table)_Name_")) AS Name, C.Rare, C.\(category) AS Category
            FROM \(link) AS A
            JOIN ID_\(table)_Name AS B ON A.\(linkKey) = B.\(key)
            JOIN DB_\(table) AS C ON A.\(linkKey) = C.\(key)
            WHERE A.Ara_ID = ? AND A.Type = ? ORDER BY A.ID
            """, [SQLValue(quest.id), SQLValue(stringLiteral: set.rawValue)]).enumerated().map { index, row throws(DatabaseError) in
            let id = try row.int("Equipment_ID")
            return DetailRow(
                index: index,
                values: [.icon(String(format: "%@_%02d%02d", iconPrefix, try row.int("Category"), try row.int("Rare")), try row.string("Name"))],
                links: [0 : Destination(module: module, entryID: id)]
            )
        }
    }

    private static func boxItems(_ set: ArenaGearSet, _ questID: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [DetailRow] {
        try await database.rows("""
            SELECT A.Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, Qty
            FROM DB_Ara_ItmBox AS A
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.Ara_ID = ? AND A.Type = ? ORDER BY A.ID
            """, [SQLValue(questID), SQLValue(stringLiteral: set.rawValue)]).enumerated().map { index, row throws(DatabaseError) in
            let itemID = try row.int("Itm_ID")
            return DetailRow(
                index: index,
                values: [.icon(String(format: "Itm_%04d", itemID), try row.string("Itm_Name")), .number(try row.int("Qty"))],
                links: [0 : Destination(module: .item, entryID: itemID)]
            )
        }
    }
}

enum ArenaQuestDetail {
    static let monsterColumns: [DetailColumn] = [.name("Monster", title: String(localized: "Monster", table: "Dex"), width: 200)]
    static let rewardColumns: [DetailColumn] = [
        .name("Item", title: String(localized: "Item", table: "Dex"), width: 200),
        .number("Qty", title: String(localized: "Quantity", table: "Dex")),
        .number("Pct", title: String(localized: "Probability", table: "Dex"), width: 64),
    ]

    static func monsterRows(_ quest: ArenaQuest, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [DetailRow] {
        let ids = quest.monsterIDs.filter { $0 > 0 }
        guard !ids.isEmpty else { return [] }
        var names: [Int : String] = [:]
        for row in try await database.rows(
            "SELECT Mon_ID, \(language.column("Mon_Name_")) AS Mon_Name FROM ID_Mon_Name WHERE Mon_ID IN (\(Set(ids).sorted().map(String.init).joined(separator: ", ")))"
        ) {
            names[try row.int("Mon_ID")] = try row.string("Mon_Name")
        }
        return ids.enumerated().map { index, id in
            DetailRow(
                index: index,
                values: [.icon(String(format: "Mon_S_%03d", id), names[id] ?? "")],
                links: (1...Monster.lastListedID).contains(id) ? [0 : Destination(module: .monster, entryID: id)] : [:]
            )
        }
    }

    static func rewardRows(_ questID: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [DetailRow] {
        try await database.rows("""
            SELECT A.Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, Qty, Pct
            FROM DB_Ara_Itm AS A
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.Ara_ID = ? ORDER BY A.ID
            """, [SQLValue(questID)]).enumerated().map { index, row throws(DatabaseError) in
            let itemID = try row.int("Itm_ID")
            return DetailRow(
                index: index,
                values: [.icon(String(format: "Itm_%04d", itemID), try row.string("Itm_Name")), .number(try row.int("Qty")), .percent(try row.double("Pct"))],
                links: [0 : Destination(module: .item, entryID: itemID)]
            )
        }
    }
}
