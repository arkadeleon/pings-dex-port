//
//  ArenaQuest.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation

/// An arena quest from `DB_Ara`, joined with its localized name and location.
struct ArenaQuest: RowDecodable, Hashable, Sendable {
    let id: Int
    let name: String
    let locationID: Int
    let location: String
    let reward: Int
    let players: Int
    /// Clear times for S, A, and B ranks in minutes.
    let timeS: Int
    let timeA: Int
    let timeB: Int
    /// `Mon1_ID`…`Mon3_ID`; `-1` is empty.
    let monsterIDs: [Int]

    var timeSText: String { "\(timeS):00" }
    var timeAText: String { "\(timeA):00" }
    var timeBText: String { "\(timeB):00" }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Ara_ID")
        name = try row.string("Ara_Name")
        locationID = try row.int("Loc_ID")
        location = try row.string("Loc_Name")
        reward = try row.int("Reward")
        players = try row.int("Player")
        timeS = try row.int("TimeS")
        timeA = try row.int("TimeA")
        timeB = try row.int("TimeB")
        monsterIDs = [
            try row.int("Mon1_ID"),
            try row.int("Mon2_ID"),
            try row.int("Mon3_ID"),
        ]
    }
}

/// One of an arena quest's five fixed gear sets (`Type` `'A'`…`'E'`).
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

/// Queries and column metadata for `DB_Ara` and its gear/reward tables.
enum ArenaQuestQueries {
    static let weaponColumns: [DetailColumn] = [
        .name("Weapon", title: String(localized: "Weapon", table: "Dex"), width: 160),
    ]
    static let armorColumns: [DetailColumn] = [
        .name("Armor", title: String(localized: "Armor", table: "Dex"), width: 160),
    ]
    static let itemColumns: [DetailColumn] = [
        .name("Item", title: String(localized: "Item Box"), width: 130),
        .number("Qty", title: String(localized: "Quantity", table: "Dex"), width: 36),
    ]
    static let monsterColumns: [DetailColumn] = [
        .name("Monster", title: String(localized: "Monster", table: "Dex"), width: 200),
    ]
    static let rewardColumns: [DetailColumn] = [
        .name("Item", title: String(localized: "Item", table: "Dex"), width: 200),
        .number("Qty", title: String(localized: "Quantity", table: "Dex")),
        .number("Pct", title: String(localized: "Probability", table: "Dex"), width: 64),
    ]

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [ArenaQuest] {
        try await database.fetch(ArenaQuest.self, select(language) + " ORDER BY A.Ara_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> ArenaQuest? {
        try await database.fetchFirst(ArenaQuest.self, select(language) + " WHERE A.Ara_ID = ?", [SQLValue(id)])
    }

    static func gear(for quest: ArenaQuest, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [ArenaGearSet : ArenaGear] {
        var result: [ArenaGearSet : ArenaGear] = [:]
        for set in ArenaGearSet.allCases {
            result[set] = ArenaGear(
                weapons: try await weapons(set, questID: quest.id, in: database, language: language),
                armor: try await armor(set, questID: quest.id, in: database, language: language),
                items: try await boxItems(set, questID: quest.id, in: database, language: language)
            )
        }
        return result
    }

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
                values: [.icon(String(format: "Mon_S_%02d", id), names[id] ?? "")],
                links: (1...Monster.lastListedID).contains(id) ? [0 : Destination(module: .monster, entryID: id)] : [:]
            )
        }
    }

    static func rewardRows(_ questID: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [DetailRow] {
        try await database.rows("""
            SELECT A.Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, Qty, Pct
            FROM DB_ItmtoAra AS A
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.Ara_ID = ? ORDER BY A.ID
            """, [SQLValue(questID)]).enumerated().map { index, row throws(DatabaseError) in
            let itemID = try row.int("Itm_ID")
            return DetailRow(
                index: index,
                values: [
                    .icon(String(format: "Itm_%04d", itemID), try row.string("Itm_Name")),
                    .number(try row.int("Qty")),
                    .percent(try row.double("Pct")),
                ],
                links: [0 : Destination(module: .item, entryID: itemID)]
            )
        }
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.Ara_ID, B.\(language.column("Ara_Name_")) AS Ara_Name, A.Loc_ID, C.\(language.column("Loc_Name_")) AS Loc_Name,
               Reward, Player, TimeS, TimeA, TimeB, Mon1_ID, Mon2_ID, Mon3_ID
        FROM DB_Ara AS A
        JOIN ID_Ara_Name AS B ON A.Ara_ID = B.Ara_ID
        JOIN ID_Loc_Name AS C ON A.Loc_ID = C.Loc_ID
        """
    }

    private static func weapons(_ set: ArenaGearSet, questID: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [DetailRow] {
        try await database.rows("""
            SELECT A.Wpn_ID, B.\(language.column("Wpn_Name_")) AS Name, C.Rare, C.Wpn_Type_ID
            FROM DB_AratoWpn AS A
            JOIN ID_Wpn_Name AS B ON A.Wpn_ID = B.Wpn_ID
            JOIN DB_Wpn AS C ON A.Wpn_ID = C.Wpn_ID
            WHERE A.Ara_ID = ? AND A.Type = ? ORDER BY A.ID
            """, [SQLValue(questID), SQLValue(stringLiteral: set.rawValue)]).enumerated().map { index, row throws(DatabaseError) in
            let id = try row.int("Wpn_ID")
            return DetailRow(
                index: index,
                values: [.icon(String(format: "Wpn_%02d%02d", try row.int("Wpn_Type_ID"), try row.int("Rare")), try row.string("Name"))],
                links: [0 : Destination(module: .weapon, entryID: id)]
            )
        }
    }

    private static func armor(_ set: ArenaGearSet, questID: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [DetailRow] {
        try await database.rows("""
            SELECT A.Amr_ID, B.\(language.column("Amr_Name_")) AS Name, C.Rare, C.Part
            FROM DB_AratoAmr AS A
            JOIN ID_Amr_Name AS B ON A.Amr_ID = B.Amr_ID
            JOIN DB_Amr AS C ON A.Amr_ID = C.Amr_ID
            WHERE A.Ara_ID = ? AND A.Type = ? ORDER BY A.ID
            """, [SQLValue(questID), SQLValue(stringLiteral: set.rawValue)]).enumerated().map { index, row throws(DatabaseError) in
            let id = try row.int("Amr_ID")
            return DetailRow(
                index: index,
                values: [.icon(String(format: "Amr_%02d%02d", try row.int("Part"), try row.int("Rare")), try row.string("Name"))],
                links: [0 : Destination(module: .armor, entryID: id)]
            )
        }
    }

    private static func boxItems(_ set: ArenaGearSet, questID: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [DetailRow] {
        try await database.rows("""
            SELECT A.Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, Qty
            FROM DB_AratoItmBox AS A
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
