//
//  Award.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation

/// An award (guild card medal) from `ID_Awd_Name`, `ID_Awd_Des`, and `ID_Awd_HowToGet` (`1–44`).
struct Award: RowDecodable, Hashable, Sendable {
    let id: Int
    let name: String
    let description: String
    let howToObtain: String

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Awd_ID")
        name = try row.string("Awd_Name")
        description = try row.string("Awd_Des")
        howToObtain = try row.string("Awd_HowToGet")
    }

    func matches(_ search: (String) -> Bool) -> Bool {
        search(name) || search(description) || search(howToObtain)
    }
}

enum AwardQueries {
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Award] {
        try await database.fetch(Award.self, """
            SELECT A.Awd_ID, A.\(language.column("Awd_Name_")) AS Awd_Name,
                   B.\(language.column("Awd_Des_")) AS Awd_Des,
                   C.\(language.column("Awd_HowToGet_")) AS Awd_HowToGet
            FROM ID_Awd_Name AS A
            JOIN ID_Awd_Des AS B ON A.Awd_ID = B.Awd_ID
            JOIN ID_Awd_HowToGet AS C ON A.Awd_ID = C.Awd_ID
            WHERE A.Awd_ID > 0
            ORDER BY A.Awd_ID
            """)
    }
}
