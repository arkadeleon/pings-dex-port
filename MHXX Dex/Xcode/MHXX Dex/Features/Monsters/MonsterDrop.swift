//
//  MonsterDrop.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import Foundation

/// A rank that a monster has drops for (`ID_Rank`): low, high and G rank, or the deviants' special ranks.
nonisolated struct MonsterDropRank: RowDecodable, Identifiable, Hashable {
    let id: Int
    let name: String

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Rank_ID")
        name = try row.string("Rank")
    }

    /// The ranks with drops for this monster, in `Rank_ID` order.
    static func all(for monsterID: Monster.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [MonsterDropRank] {
        try await database.query("""
            SELECT Rank_ID, \(language.column(prefix: "Rank_")) AS Rank FROM ID_Rank
            WHERE Rank_ID IN (SELECT Rank_ID FROM DB_ItmtoMon WHERE Mon_ID = ? AND Itm_ID <> -1)
            ORDER BY Rank_ID
            """, [SQLValue(monsterID)])
    }
}

/// One reward from a monster (`DB_ItmtoMon`): a carve, capture, shiny drop or part break.
nonisolated struct MonsterDrop: RowDecodable, Identifiable, Hashable {
    let id: Int
    /// How the item is obtained, such as "Body Carve" or "Wound Head".
    let method: String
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
        method = try row.string("Mon_GetItmType")
        itemID = try row.int("Itm_ID")
        itemName = try row.string("Itm_Name")
        quantity = try row.int("Qty")
        chance = try row.double("Pct")
    }

    /// Mirrors the Windows app's per-rank drop queries (data layer `ᜄ`).
    static func all(for monsterID: Monster.ID, rankID: MonsterDropRank.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [MonsterDrop] {
        try await database.query("""
            SELECT A.ID, A.Itm_ID, C.\(language.column(prefix: "Itm_Name_")) AS Itm_Name, Qty, Pct,
                   B.\(language.column(prefix: "Mon_GetItmType_")) AS Mon_GetItmType
            FROM DB_ItmtoMon AS A
            JOIN ID_Mon_GetItmType AS B ON A.Mon_GetItmType_ID = B.Mon_GetItmType_ID
            JOIN ID_Itm_Name AS C ON A.Itm_ID = C.Itm_ID
            WHERE A.Itm_ID <> -1 AND A.Mon_ID = ? AND A.Rank_ID = ?
            ORDER BY A.ID
            """, [SQLValue(monsterID), SQLValue(rankID)])
    }

    /// Groups drops by method, keeping the order in which each method first appears.
    static func grouped(_ drops: [MonsterDrop]) -> [(method: String, drops: [MonsterDrop])] {
        var groups: [(method: String, drops: [MonsterDrop])] = []
        for drop in drops {
            if let index = groups.firstIndex(where: { $0.method == drop.method }) {
                groups[index].drops.append(drop)
            } else {
                groups.append((drop.method, [drop]))
            }
        }
        return groups
    }
}
