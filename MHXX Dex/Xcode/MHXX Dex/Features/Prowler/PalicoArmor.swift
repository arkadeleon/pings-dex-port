//
//  PalicoArmor.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/13.
//

import Foundation

/// A Palico armor slot: `DB_PeliAmr.Part` 11 (head) or 12 (body).
///
/// The Windows app shows these only as the icon checkboxes `Amr_1101` and `Amr_1201`, so the names
/// are app strings.
nonisolated enum PalicoArmorPart: Int, CaseIterable, Identifiable, Hashable, Sendable {
    case head = 11
    case body = 12

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .head: "Head"
        case .body: "Body"
        }
    }

    /// The rarity-1 icon, which the Windows app puts on the part checkbox.
    var iconName: String {
        "Amr_\(rawValue)01"
    }
}

/// A Palico armor piece from `DB_PeliAmr`, mirroring form `u`'s list query.
nonisolated struct PalicoArmor: RowDecodable, Identifiable, Hashable {
    let id: Int
    let name: String
    let part: PalicoArmorPart
    let rarity: Int
    let defense: Int
    /// Fire, water, thunder, ice and dragon, matching `Stat_01`…`Stat_05`.
    let resistances: [Int]
    let price: Int

    var iconName: String {
        String(format: "Amr_%02d%02d", part.rawValue, rarity)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("PeliAmr_ID")
        name = try row.string("PeliAmr_Name")
        part = PalicoArmorPart(rawValue: try row.int("Part")) ?? .head
        rarity = try row.int("Rare")
        defense = try row.int("Def")
        resistances = [
            try row.int("Res_Fire"), try row.int("Res_Water"), try row.int("Res_Thunder"),
            try row.int("Res_Ice"), try row.int("Res_Dragon"),
        ]
        price = try row.int("Price")
    }

    /// Mirrors form `u`'s list query with both part checkboxes checked and no name search.
    /// The port applies the part filter and the search in memory.
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [PalicoArmor] {
        try await database.query(select(language) + " WHERE A.PeliAmr_ID > 0 ORDER BY A.PeliAmr_ID")
    }

    static func find(_ id: PalicoArmor.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> PalicoArmor? {
        try await database.queryFirst(select(language) + " WHERE A.PeliAmr_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.PeliAmr_ID, B.\(language.column(prefix: "PeliAmr_Name_")) AS PeliAmr_Name, Part, Rare, Def,
               Res_Fire, Res_Water, Res_Thunder, Res_Ice, Res_Dragon, Price
        FROM DB_PeliAmr AS A JOIN ID_PeliAmr_Name AS B ON A.PeliAmr_ID = B.PeliAmr_ID
        """
    }
}
