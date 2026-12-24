//
//  Combination.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/21.
//

import DexAppKit
import Foundation

/// A combination from form `x`'s query: `DB_ItmtoCbo` with its three items' names, in
/// `Cbo_ID` order.
struct Combination: RowDecodable, Hashable, Sendable {
    let id: Int
    let resultID: Int
    let result: String
    let itemAID: Int
    let itemA: String
    let itemBID: Int
    let itemB: String
    /// Text such as "95%".
    let success: String
    /// Text such as "1" or "2 ~ 4".
    let quantity: String

    var resultIconName: String {
        String(format: "Itm_%04d", resultID)
    }

    var itemAIconName: String {
        String(format: "Itm_%04d", itemAID)
    }

    var itemBIconName: String {
        String(format: "Itm_%04d", itemBID)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Cbo_ID")
        resultID = try row.int("ItmC_ID")
        result = try row.string("ItmC_Name")
        itemAID = try row.int("ItmA_ID")
        itemA = try row.string("ItmA_Name")
        itemBID = try row.int("ItmB_ID")
        itemB = try row.string("ItmB_Name")
        success = try row.string("Succ")
        quantity = try row.string("Qty")
    }

    /// Whether the search matches, as form `x`'s `ItmC_Name`, `ItmA_Name` or `ItmB_Name`
    /// `LIKE` does.
    func matches(_ search: (String) -> Bool) -> Bool {
        search(result) || search(itemA) || search(itemB)
    }
}

enum CombinationQueries {
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Combination] {
        let name = language.column("Itm_Name_")
        return try await database.fetch(
            Combination.self,
            """
            SELECT A.Cbo_ID, A.ItmC_ID, B.\(name) AS ItmC_Name, A.ItmA_ID, C.\(name) AS ItmA_Name, A.ItmB_ID, D.\(name) AS ItmB_Name, Succ, Qty
            FROM DB_ItmtoCbo AS A
            JOIN ID_Itm_Name AS B ON A.ItmC_ID = B.Itm_ID
            JOIN ID_Itm_Name AS C ON A.ItmA_ID = C.Itm_ID
            JOIN ID_Itm_Name AS D ON A.ItmB_ID = D.Itm_ID
            ORDER BY A.Cbo_ID
            """
        )
    }

    /// Form `x`'s success cell colors, from 100% (dark green) down to 55% (red).
    static func successStyle(_ success: String) -> TableCellStyle? {
        let colors: [String : RGBColor] = [
            "100%": RGBColor(78, 168, 74), "95%": RGBColor(140, 214, 137), "90%": RGBColor(172, 255, 172),
            "75%": RGBColor(255, 255, 104), "65%": RGBColor(252, 170, 127), "55%": RGBColor(249, 92, 123),
        ]
        return colors[success].map { TableCellStyle(background: $0, textColor: .black) }
    }
}
