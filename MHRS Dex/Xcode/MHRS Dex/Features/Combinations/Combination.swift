//
//  Combination.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation

/// A crafting combination from `DB_ItmtoCbo`.
struct Combination: RowDecodable, Hashable, Sendable {
    let id: Int
    let resultID: Int
    let resultIcon: Int
    let resultColor: Int
    let result: String
    let itemAID: Int
    let itemAIcon: Int
    let itemAColor: Int
    let itemA: String
    /// −1 for single-item recipes (such as Herb → Potion).
    let itemBID: Int
    let itemBIcon: Int?
    let itemBColor: Int?
    let itemB: String
    let success: String
    let quantity: Int

    var resultIconName: String {
        ItemQuery.iconName(icon: resultIcon, color: resultColor)
    }

    var itemAIconName: String {
        ItemQuery.iconName(icon: itemAIcon, color: itemAColor)
    }

    var itemBIconName: String? {
        guard itemBID > 0, let itemBIcon, let itemBColor else { return nil }
        return ItemQuery.iconName(icon: itemBIcon, color: itemBColor)
    }

    var itemBText: String {
        itemBID > 0 ? itemB : "–"
    }

    func matches(_ search: (String) -> Bool) -> Bool {
        search(result) || search(itemA) || (itemBID > 0 && search(itemB))
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Cbo_ID")
        resultID = try row.int("ItmC_ID")
        resultIcon = try row.int("ItmC_Icon")
        resultColor = try row.int("ItmC_Color")
        result = try row.string("ItmC_Name")
        itemAID = try row.int("ItmA_ID")
        itemAIcon = try row.int("ItmA_Icon")
        itemAColor = try row.int("ItmA_Color")
        itemA = try row.string("ItmA_Name")
        itemBID = try row.int("ItmB_ID")
        itemBIcon = try row.optionalInt("ItmB_Icon")
        itemBColor = try row.optionalInt("ItmB_Color")
        itemB = try row.string("ItmB_Name")
        success = try row.string("Succ")
        quantity = try row.int("Qty")
    }
}

/// Queries for `DB_ItmtoCbo`.
enum CombinationQuery {
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Combination] {
        let name = language.column("Itm_Name_")
        let sql = """
        SELECT A.Cbo_ID,
               A.ItmC_ID, IC.Icon AS ItmC_Icon, IC.Color AS ItmC_Color, B.\(name) AS ItmC_Name,
               A.ItmA_ID, IA.Icon AS ItmA_Icon, IA.Color AS ItmA_Color, C.\(name) AS ItmA_Name,
               A.ItmB_ID, IB.Icon AS ItmB_Icon, IB.Color AS ItmB_Color, D.\(name) AS ItmB_Name,
               A.Succ, A.Qty
        FROM DB_ItmtoCbo AS A
        JOIN DB_Itm AS IC ON A.ItmC_ID = IC.Itm_ID
        JOIN ID_Itm_Name AS B ON A.ItmC_ID = B.Itm_ID
        JOIN DB_Itm AS IA ON A.ItmA_ID = IA.Itm_ID
        JOIN ID_Itm_Name AS C ON A.ItmA_ID = C.Itm_ID
        LEFT JOIN DB_Itm AS IB ON A.ItmB_ID = IB.Itm_ID
        JOIN ID_Itm_Name AS D ON A.ItmB_ID = D.Itm_ID
        ORDER BY A.Cbo_ID
        """
        return try await database.fetch(Combination.self, sql)
    }
}
