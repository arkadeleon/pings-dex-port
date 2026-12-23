//
//  Monster.swift
//  MH4G Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation

/// A monster from `ID_Mon_Name`, with its name in the game data language.
struct Monster: RowDecodable, Hashable {
    let id: Int
    let name: String

    /// Monsters are IDs 1–106 (`Old Fatalis`). ID 0 is "N/A" and 107–109 are quest markers
    /// ("Unstable", "Frenzy", "Apex").
    static let lastListedID = 106

    /// The 20 px list icon.
    var iconName: String {
        String(format: "Mon_S_%03d", id)
    }

    /// The 72 px detail icon.
    var largeIconName: String {
        String(format: "Mon_B_%03d", id)
    }

    /// The hitzone map with part numbers, which only large monsters have.
    var partMapName: String {
        String(format: "MonPart_%03d", id)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Mon_ID")
        name = try row.string("Mon_Name")
    }
}

enum MonsterQueries {
    /// All listed monsters (IDs 1–106), in ID order.
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Monster] {
        try await database.fetch(
            Monster.self,
            select(language) + " WHERE Mon_ID BETWEEN 1 AND ? ORDER BY Mon_ID",
            [SQLValue(Monster.lastListedID)]
        )
    }

    /// The monster with ID `id`, or `nil` when it isn't a listed monster.
    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Monster? {
        guard (1...Monster.lastListedID).contains(id) else { return nil }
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
