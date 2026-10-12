//
//  Item.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/10.
//

import Foundation

/// An item from `DB_Itm`, with its name in the chosen game language.
nonisolated struct Item: RowDecodable, Identifiable, Hashable {
    let id: Int
    let name: String
    let rarity: Int
    /// How many can be carried at once.
    let carryLimit: Int
    let sellPrice: Int
    let buyPrice: Int

    /// The Windows app lists items up to this ID; higher IDs are bowgun ammo and coatings,
    /// which appear in the ammo screens instead.
    static let maximumListedID = 2880

    /// The rarities of the listed items.
    static let rarities = 1...9

    var iconName: String {
        String(format: "Itm_%04d", id)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Itm_ID")
        name = try row.string("Itm_Name")
        rarity = try row.int("Rare")
        carryLimit = try row.int("Max")
        sellPrice = try row.int("Sell")
        buyPrice = try row.int("Buy")
    }

    /// Mirrors the Windows app's item list query (form `d`).
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Item] {
        try await database.query(
            select(language) + " WHERE A.Itm_ID BETWEEN 1 AND ? ORDER BY A.Itm_ID",
            [SQLValue(maximumListedID)]
        )
    }

    static func find(_ id: Item.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Item? {
        try await database.queryFirst(select(language) + " WHERE A.Itm_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.Itm_ID AS Itm_ID, B.\(language.column(prefix: "Itm_Name_")) AS Itm_Name, Rare, Max, Sell, Buy
        FROM DB_Itm AS A JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
        """
    }
}
