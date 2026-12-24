//
//  Item.swift
//  MHR Dex
//
//  Created by Leon Li on 2026/12/24.
//

import DexAppKit
import Foundation

/// An item from `DB_Itm`, with its name in the game data language.
struct Item: RowDecodable, Hashable, Sendable {
    let id: Int
    let name: String
    let rarity: Int
    /// How many fit in the item pouch.
    let carryLimit: Int
    let sequence: Int
    let icon: Int
    let color: Int
    let sellPrice: Int
    let buyPrice: Int

    var iconName: String {
        ItemQuery.iconName(icon: icon, color: color)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Itm_ID")
        name = try row.string("Itm_Name")
        rarity = try row.int("Rare")
        carryLimit = try row.int("Max")
        sequence = try row.int("Seq")
        icon = try row.int("Icon")
        color = try row.int("Color")
        sellPrice = try row.int("Sell")
        buyPrice = try row.int("Buy")
    }
}

/// Queries for `DB_Itm`.
enum ItemQuery {
    static let rarities = 1...7

    static func iconName(icon: Int, color: Int) -> String {
        String(format: "Itm_%03d_%02d", icon, color)
    }

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Item] {
        try await database.fetch(Item.self, select(language) + " WHERE A.Valid = 1 ORDER BY A.Seq, A.Itm_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Item? {
        try await database.fetchFirst(Item.self, select(language) + " WHERE A.Itm_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.Itm_ID AS Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name,
               A.Rare, A.Max, A.Seq, A.Icon, A.Color, A.Sell, A.Buy
        FROM DB_Itm AS A
        JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
        """
    }
}
