//
//  HuntingFleetDestination.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation

/// A Hunting Fleet destination from `ID_Flt_Name` (`1–11`).
struct HuntingFleetDestination: RowDecodable, Hashable, Sendable {
    let id: Int
    let name: String

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Flt_ID")
        name = try row.string("Flt_Name")
    }
}

enum HuntingFleetQueries {
    /// `DB_ItmtoFlt.Type`: A, B, and C reward lines for each destination.
    static let rewardLines: [(type: String, title: String)] = [
        ("A", String(localized: "LineA", table: "Dex")),
        ("B", String(localized: "LineB", table: "Dex")),
        ("C", String(localized: "LineC", table: "Dex")),
    ]

    static let sections: [DetailSectionSpec] = rewardLines.map { line in
        DetailSectionSpec(id: "Line\(line.type)", title: line.title, columns: [
            .name("Item", title: String(localized: "Item", table: "Dex"), width: 200),
            .number("Qty", title: String(localized: "Quantity", table: "Dex")),
            .number("Pct", title: String(localized: "Probability", table: "Dex"), width: 64),
        ], autosaveName: "HuntingFleetDetail.line\(line.type)")
    }

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [HuntingFleetDestination] {
        try await database.fetch(
            HuntingFleetDestination.self,
            "SELECT Flt_ID, \(language.column("Flt_Name_")) AS Flt_Name FROM ID_Flt_Name WHERE Flt_ID > 0 ORDER BY Flt_ID"
        )
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> HuntingFleetDestination? {
        try await database.fetchFirst(
            HuntingFleetDestination.self,
            "SELECT Flt_ID, \(language.column("Flt_Name_")) AS Flt_Name FROM ID_Flt_Name WHERE Flt_ID = ?",
            [SQLValue(id)]
        )
    }

    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let destination = try await find(id, in: database, language: language) else { return nil }
        var detail = EntryDetail(title: destination.name)
        for line in rewardLines {
            detail.rows["Line\(line.type)"] = try await database.rows("""
                SELECT A.Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, A.Qty, A.Pct
                FROM DB_ItmtoFlt AS A
                JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
                WHERE A.Flt_ID = ? AND A.Type = ? ORDER BY A.ID
                """, [SQLValue(id), SQLValue(stringLiteral: line.type)]).enumerated().map { index, row throws(DatabaseError) in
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
        return detail
    }
}
