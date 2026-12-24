//
//  Award.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/21.
//

import DexAppKit
import Foundation

/// An award (guild card medal) from `ID_Awd_Name` and `ID_Awd_Des`. Form `m` shows the 132
/// awards as icon radios (`Awd_001`…`Awd_132`) and their name and description below.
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

    func matches(_ search: (String) -> Bool) -> Bool {
        search(name) || search(description)
    }
}

enum AwardQueries {
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Award] {
        try await database.fetch(
            Award.self,
            """
            SELECT A.Awd_ID, A.\(language.column("Awd_Name_")) AS Awd_Name, B.\(language.column("Awd_Des_")) AS Awd_Des
            FROM ID_Awd_Name AS A JOIN ID_Awd_Des AS B ON A.Awd_ID = B.Awd_ID
            WHERE A.Awd_ID > 0
            ORDER BY A.Awd_ID
            """
        )
    }
}
