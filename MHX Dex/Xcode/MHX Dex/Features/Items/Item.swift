//
//  Item.swift
//  MHX Dex
//
//  Created by Leon Li on 2026/12/24.
//

import DexAppKit
import Foundation

/// An item from `DB_Itm`, with its name in the game data language.
struct Item: RowDecodable, Hashable {
    let id: Int
    let name: String
    let rarity: Int
    /// How many fit in the item pouch.
    let carryLimit: Int
    let sellPrice: Int
    let buyPrice: Int

    /// The exe lists items up to this ID (`WHERE Itm_ID <= 1856`). Higher IDs (1857–1897)
    /// are internal bowgun ammo, which appear in the Bowgun Ammo screen instead.
    static let lastListedID = 1856

    /// The rarities of the listed items.
    static let rarities = 1...7

    var iconName: String {
        "Itm_" + String(format: "%04d", id)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Itm_ID")
        name = try row.string("Itm_Name")
        rarity = try row.int("Rare")
        carryLimit = try row.int("Max")
        sellPrice = try row.int("Sell")
        buyPrice = try row.int("Buy")
    }
}

enum ItemQueries {
    /// The item list, in ID order.
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Item] {
        try await database.fetch(
            Item.self,
            select(language) + " WHERE A.Itm_ID <= ? ORDER BY A.Itm_ID",
            [SQLValue(Item.lastListedID)]
        )
    }

    /// The item with ID `id`, including internal bowgun ammo that the list leaves out.
    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Item? {
        try await database.fetchFirst(
            Item.self,
            select(language) + " WHERE A.Itm_ID = ?",
            [SQLValue(id)]
        )
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.Itm_ID AS Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, Rare, Max, Sell, Buy
        FROM DB_Itm AS A JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
        """
    }
}
