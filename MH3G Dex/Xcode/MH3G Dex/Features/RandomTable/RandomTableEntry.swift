//
//  RandomTableEntry.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation

/// Queries and metadata for MH3G's 17 charm tables (`DB_Rnd` joined with `DB_Tls`).
enum RandomTableQueries {
    /// All 17 charm tables (`1…17`).
    static let allTables = Array(1...17)

    /// Seed counts per charm table; tables 11, 12, 15, 16, and 17 are the cursed tables.
    static let seedCounts: [Int : Int] = [
        1 : 5400, 2 : 5400, 3 : 5400, 4 : 5400, 5 : 5400,
        6 : 5400, 7 : 5400, 8 : 5400, 9 : 5400, 10 : 5400,
        11 : 200, 12 : 54,
        13 : 5400, 14 : 5400,
        15 : 200, 16 : 54, 17 : 54,
    ]

    static func tableTitle(_ table: Int) -> String {
        if let count = seedCounts[table] {
            return "T\(table) (\(count.formatted()))"
        }
        return "T\(table)"
    }

    static func charmOptions(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [FilterGroup.Option] {
        try await database.rows("""
            SELECT Itm_ID AS ID, \(language.column("Itm_Name_")) AS Name
            FROM ID_Itm_Name
            WHERE Itm_ID IN (39, 40, 41, 42)
            ORDER BY Itm_ID
            """).map { row throws(DatabaseError) in
            FilterGroup.Option(value: try row.int("ID"), title: try row.string("Name"))
        }
    }

    static func entries(
        table: Int,
        charmIDs: Set<Int>,
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [CharmTalisman] {
        let activeCharms = charmIDs.isEmpty ? TalismanQueries.charmIDs : charmIDs.sorted()
        let placeholders = Array(repeating: "?", count: activeCharms.count).joined(separator: ", ")
        var arguments = [SQLValue(table)]
        arguments.append(contentsOf: activeCharms.map(SQLValue.init))
        return try await database.fetch(CharmTalisman.self, """
            \(TalismanQueries.selectColumns(language))
            \(TalismanQueries.fromClause)
            WHERE R.Rnd_Table = ? AND A.Itm_ID IN (\(placeholders))
            ORDER BY R.Rnd_ID_Display, A.Itm_ID
            """, arguments)
    }
}
