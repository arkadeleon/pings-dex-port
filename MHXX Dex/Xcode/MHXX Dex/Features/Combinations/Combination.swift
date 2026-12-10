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
nonisolated struct Combination: RowDecodable, Hashable, Sendable {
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

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Combination] {
        try await database.fetch(Combination.self, select(language) + " ORDER BY A.Cbo_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Combination? {
        try await database.fetchFirst(Combination.self, select(language) + " WHERE A.Cbo_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        let name = language.column("Itm_Name_")
        return """
            SELECT A.Cbo_ID, A.ItmC_ID, B.\(name) AS ItmC_Name, A.ItmA_ID, C.\(name) AS ItmA_Name, A.ItmB_ID, D.\(name) AS ItmB_Name, Succ, Qty
            FROM DB_ItmtoCbo AS A
            JOIN ID_Itm_Name AS B ON A.ItmC_ID = B.Itm_ID
            JOIN ID_Itm_Name AS C ON A.ItmA_ID = C.Itm_ID
            JOIN ID_Itm_Name AS D ON A.ItmB_ID = D.Itm_ID
            """
    }

    /// Form `x`'s success cell colors, from 100% (dark green) down to 55% (red).
    static func successStyle(_ success: String) -> TableCellStyle? {
        let colors: [String: RGBColor] = [
            "100%": RGBColor(78, 168, 74), "95%": RGBColor(140, 214, 137), "90%": RGBColor(172, 255, 172),
            "75%": RGBColor(255, 255, 104), "65%": RGBColor(252, 170, 127), "55%": RGBColor(249, 92, 123),
        ]
        return colors[success].map { TableCellStyle(background: $0, textColor: .black) }
    }

    /// The combination's two items and its odds, each item opening its page.
    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let combination = try await find(id, in: database, language: language) else { return nil }
        var detail = EntryDetail(iconName: String(format: "Itm_%04d", combination.resultID), title: combination.result)
        detail.stats = [
            (String(localized: "ItemA", table: "Dex"), combination.itemA),
            (String(localized: "ItemB", table: "Dex"), combination.itemB),
            (String(localized: "SuccessPercent", table: "Dex"), combination.success),
            (String(localized: "Quantity", table: "Dex"), combination.quantity),
        ]
        detail.statLinks = [
            0: Destination(module: .item, entryID: combination.itemAID),
            1: Destination(module: .item, entryID: combination.itemBID),
        ]
        return detail
    }
}
