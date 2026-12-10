//
//  Monster.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import DexAppKit
import Foundation

/// A monster from `ID_Mon_Name`, with its name in the game data language.
nonisolated struct Monster: RowDecodable, Hashable {
    let id: Int
    let name: String

    /// The exe lists monsters up to this ID (form `w`'s `BETWEEN 1 AND 129`). 0 is "Deliver"
    /// and 130 "Unstable", which quests use as monster slots.
    static let lastListedID = 129

    /// The 20 px list icon.
    var iconName: String {
        String(format: "Mon_S_%03d", id)
    }

    /// The 72 px detail icon.
    var largeIconName: String {
        String(format: "Mon_B_%03d", id)
    }

    /// The hitzone map with the part numbers, which only large monsters have.
    var partMapName: String {
        String(format: "MonPart_%03d", id)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Mon_ID")
        name = try row.string("Mon_Name")
    }

    /// Form `w`'s monster list, in ID order.
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Monster] {
        try await database.fetch(Monster.self, select(language) + " WHERE Mon_ID BETWEEN 1 AND ? ORDER BY Mon_ID", [SQLValue(lastListedID)])
    }

    /// The monster with ID `id`, or `nil` when it isn't a listed monster.
    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Monster? {
        guard (1...lastListedID).contains(id) else { return nil }
        return try await database.fetchFirst(Monster.self, select(language) + " WHERE Mon_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        "SELECT Mon_ID, \(language.column("Mon_Name_")) AS Mon_Name FROM ID_Mon_Name"
    }
}
