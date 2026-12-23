//
//  ArgosyTrade.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation

/// An Argosy Captain trade entry from `DB_ItmtoAct`, in `Act_ID` order.
struct ArgosyTrade: RowDecodable, Hashable, Sendable {
    let id: Int
    let itemID: Int
    let itemName: String
    /// Trade value: either resource points (e.g. `"60"`, `"500"`) or rare commodity stars (e.g. `"1★"`–`"7★"`).
    let point: String
    /// `'O'` (Item Out / trade to captain) or `'I'` (Item In / receive from captain).
    let type: String
    /// `ID_Act_Loc` 1–3 (`Farmer Realm`, `Hunter Realm`, `Wyverian Hub`), or `-1` (`"---"`) for `'O'`.
    let locationID: Int
    let location: String

    var itemIconName: String {
        String(format: "Itm_%04d", itemID)
    }

    var typeID: Int {
        type == "I" ? 2 : 1
    }

    var typeText: String {
        type == "I"
            ? String(localized: "ItemIn", table: "Dex")
            : String(localized: "ItemOut", table: "Dex")
    }

    var locationText: String {
        locationID > 0 ? location : "–"
    }

    /// Sort key placing numeric resource points before star-ranked rare commodities (`1★`–`7★`).
    var pointSortValue: Int {
        if let value = Int(point) {
            return value
        }
        if point.hasSuffix("★"), let stars = Int(point.dropLast()) {
            return 100_000 + stars
        }
        return Int.max
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Act_ID")
        itemID = try row.int("Itm_ID")
        itemName = try row.string("Itm_Name")
        point = try row.string("Pt")
        type = try row.string("Type")
        locationID = try row.int("Act_Loc_ID")
        location = try row.string("Act_Loc")
    }

    func matches(_ search: (String) -> Bool) -> Bool {
        search(itemName) || (locationID > 0 && search(location)) || search(point)
    }
}

enum ArgosyTradeQueries {
    static var typeOptions: [FilterGroup.Option] {
        [
            FilterGroup.Option(value: 1, title: String(localized: "ItemOut", table: "Dex")),
            FilterGroup.Option(value: 2, title: String(localized: "ItemIn", table: "Dex")),
        ]
    }

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [ArgosyTrade] {
        try await database.fetch(ArgosyTrade.self, """
            SELECT A.Act_ID, A.Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name,
                   A.Pt, A.Type, A.Act_Loc_ID, C.\(language.column("Act_Loc_")) AS Act_Loc
            FROM DB_ItmtoAct AS A
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            JOIN ID_Act_Loc AS C ON A.Act_Loc_ID = C.Act_Loc_ID
            ORDER BY A.Act_ID
            """)
    }

    static func locationOptions(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [FilterGroup.Option] {
        try await database.rows("""
            SELECT Act_Loc_ID AS ID, \(language.column("Act_Loc_")) AS Name
            FROM ID_Act_Loc
            WHERE Act_Loc_ID > 0
            ORDER BY Act_Loc_ID
            """).map { row throws(DatabaseError) in
            FilterGroup.Option(value: try row.int("ID"), title: try row.string("Name"))
        }
    }
}
