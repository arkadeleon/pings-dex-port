//
//  HornMelody.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation

/// A Hunting Horn melody effect from `DB_HHSong`.
struct HornMelody: RowDecodable, Hashable, Sendable {
    let id: Int
    let name: String
    /// Duration in seconds, or `0` for instant effects (such as Health Recovery or Sonic Wave).
    let duration: Int
    let description: String

    var durationText: String {
        duration > 0 ? "\(duration)s" : "–"
    }

    func matches(_ search: (String) -> Bool) -> Bool {
        search(name) || search(description)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("HHSong_ID")
        name = try row.string("HHSong_Name")
        duration = try row.int("Duration")
        description = try row.string("HHSong_Des")
    }
}

/// Queries for `DB_HHSong`.
enum HornMelodyQuery {
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [HornMelody] {
        try await database.fetch(HornMelody.self, select(language) + " ORDER BY A.HHSong_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> HornMelody? {
        try await database.fetchFirst(HornMelody.self, select(language) + " WHERE A.HHSong_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.HHSong_ID, A.Duration,
               B.\(language.column("HHSong_Name_")) AS HHSong_Name,
               C.\(language.column("HHSong_Des_")) AS HHSong_Des
        FROM DB_HHSong AS A
        JOIN ID_Wpn_HHSong_Name AS B ON A.HHSong_ID = B.HHSong_ID
        JOIN ID_Wpn_HHSong_Des AS C ON A.HHSong_ID = C.HHSong_ID
        """
    }
}

/// Detail loader for a Hunting Horn melody: duration, effect description, and playable horns.
enum HornMelodyDetail {
    static let sections: [DetailSectionSpec] = [
        DetailSectionSpec(id: "Weapons", title: String(localized: "Weapon", table: "Dex"), columns: [
            .name("Weapon", title: String(localized: "Weapon", table: "Dex"), width: 220),
            .number("Rare", title: String(localized: "Rare", table: "Dex")),
            .number("Attack", title: String(localized: "Attack", table: "Dex"), width: 54),
            .number("Affinity", title: String(localized: "Affinity", table: "Dex"), width: 58),
        ], autosaveName: "HornMelodyDetail.weapons"),
    ]

    static func load(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let melody = try await HornMelodyQuery.find(id, in: database, language: language) else {
            return nil
        }

        let weapons = try await database.rows("""
            SELECT A.Wpn_ID, B.Wpn_Type_ID, B.Rare, B.Atk, B.Affinity, C.\(language.column("Wpn_Name_")) AS Wpn_Name
            FROM DB_WpntoHHSong AS A
            JOIN DB_Wpn AS B ON A.Wpn_ID = B.Wpn_ID
            JOIN ID_Wpn_Name AS C ON A.Wpn_ID = C.Wpn_ID
            WHERE A.HHSong_ID = ? AND B.Valid = 1
            ORDER BY A.Wpn_ID
            """, [SQLValue(id)]).enumerated().map { index, row throws(DatabaseError) in
            let weaponID = try row.int("Wpn_ID")
            let icon = String(format: "Wpn_%02d%02d", try row.int("Wpn_Type_ID"), try row.int("Rare"))
            return DetailRow(
                index: index,
                values: [
                    .icon(icon, try row.string("Wpn_Name")),
                    .number(try row.int("Rare")),
                    .dashedNumber(try row.int("Atk")),
                    .text(NumberText.percentOrDash(try row.double("Affinity"))),
                ],
                links: [0 : Destination(module: .weapon, entryID: weaponID)]
            )
        }

        return EntryDetail(
            iconName: "Module_HHSong",
            title: melody.name,
            stats: [
                (String(localized: "Duration"), melody.durationText),
            ],
            text: melody.description,
            rows: ["Weapons" : weapons]
        )
    }
}
