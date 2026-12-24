//
//  Award.swift
//  MHX Dex
//
//  Created by Leon Li on 2026/12/24.
//

import DexAppKit
import Foundation

/// An award (guild card medal) from `ID_Awd_Name` and `ID_Awd_Des`. MHX has 100
/// awards (`Awd_001`…`Awd_100`).
struct Award: RowDecodable, Hashable, Sendable {
    let id: Int
    let name: String
    let description: String

    var iconName: String {
        String(format: "Awd_%03d", id)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Awd_ID")
        name = try row.string("Awd_Name")
        description = try row.string("Awd_Des")
    }
}

enum AwardQueries {
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Award] {
        try await database.fetch(Award.self, select(language) + " WHERE A.Awd_ID > 0 ORDER BY A.Awd_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Award? {
        try await database.fetchFirst(Award.self, select(language) + " WHERE A.Awd_ID = ?", [SQLValue(id)])
    }

    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let award = try await find(id, in: database, language: language) else { return nil }
        var detail = EntryDetail(iconName: award.iconName, title: award.name)
        detail.text = award.description
        return detail
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.Awd_ID, A.\(language.column("Awd_Name_")) AS Awd_Name, B.\(language.column("Awd_Des_")) AS Awd_Des
        FROM ID_Awd_Name AS A JOIN ID_Awd_Des AS B ON A.Awd_ID = B.Awd_ID
        """
    }
}
