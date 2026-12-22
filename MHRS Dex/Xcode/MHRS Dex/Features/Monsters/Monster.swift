//
//  Monster.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation

/// A monster from `ID_Mon_Name`, with its name in the game data language.
struct Monster: RowDecodable, Hashable, Sendable {
    let id: Int
    let name: String

    /// The 20 px list icon.
    var iconName: String {
        String(format: "Mon_S_%03d", id)
    }

    /// The 72 px detail icon.
    var largeIconName: String {
        String(format: "Mon_B_%03d", id)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Mon_ID")
        name = try row.string("Mon_Name")
    }
}

/// Queries for `ID_Mon_Name`.
enum MonsterQuery {
    /// Monster ID 0 is the "Deliver" quest placeholder; real monsters start at 1.
    static let firstListedID = 1

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Monster] {
        try await database.fetch(
            Monster.self,
            select(language) + " WHERE Mon_ID >= ? ORDER BY Mon_ID",
            [SQLValue(firstListedID)]
        )
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Monster? {
        guard id >= firstListedID else { return nil }
        return try await database.fetchFirst(
            Monster.self,
            select(language) + " WHERE Mon_ID = ?",
            [SQLValue(id)]
        )
    }

    private static func select(_ language: GameLanguage) -> String {
        "SELECT Mon_ID, \(language.column("Mon_Name_")) AS Mon_Name FROM ID_Mon_Name"
    }
}
