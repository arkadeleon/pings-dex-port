//
//  Item.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation

/// An item from `DB_Itm`, with its name in the game data language.
struct Item: RowDecodable, Hashable, Sendable {
    let id: Int
    let name: String
    let rarity: Int
    /// How many fit in the item pouch (`-1` for unlimited, e.g. Normal S Lv1).
    let carryLimit: Int
    let sellPrice: Int
    let buyPrice: Int

    /// The rarities of items in `DB_Itm`.
    static let rarities = 1...9

    var iconName: String {
        String(format: "Itm_%04d", id)
    }

    var carryText: String {
        carryLimit < 0 ? "∞" : NumberText.dashForZero(carryLimit)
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
    /// All items in `DB_Itm`, in ID order.
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Item] {
        try await database.fetch(Item.self, select(language) + " ORDER BY A.Itm_ID")
    }

    /// The item with ID `id`.
    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Item? {
        try await database.fetchFirst(Item.self, select(language) + " WHERE A.Itm_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.Itm_ID AS Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, Rare, Max, Sell, Buy
        FROM DB_Itm AS A JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
        """
    }
}
