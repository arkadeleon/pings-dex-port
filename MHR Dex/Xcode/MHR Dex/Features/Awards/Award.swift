//
//  Award.swift
//  MHR Dex
//
//  Created by Leon Li on 2026/12/24.
//

import DexAppKit
import Foundation

/// A Guild Card award from `ID_Awd_Name` and `ID_Awd_Des`.
struct Award: RowDecodable, Hashable, Sendable {
    let id: Int
    let name: String
    let description: String

    var iconName: String {
        String(format: "Awd_%02d", id)
    }

    func matches(_ search: (String) -> Bool) -> Bool {
        search(name) || search(description)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Awd_ID")
        name = try row.string("Awd_Name")
        description = try row.string("Awd_Des")
    }
}

/// Queries for Guild Card awards (`mhr.sqlite` names the key column `Amr_ID`).
enum AwardQuery {
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Award] {
        try await database.fetch(Award.self, """
            SELECT A.Amr_ID AS Awd_ID, A.\(language.column("Awd_Name_")) AS Awd_Name, B.\(language.column("Awd_Des_")) AS Awd_Des
            FROM ID_Awd_Name AS A
            JOIN ID_Awd_Des AS B ON A.Amr_ID = B.Amr_ID
            WHERE A.Amr_ID > 0
            ORDER BY A.Amr_ID
            """)
    }
}
