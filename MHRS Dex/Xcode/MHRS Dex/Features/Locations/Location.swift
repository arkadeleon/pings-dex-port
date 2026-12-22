//
//  Location.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation

/// A hunting location from `ID_Loc_Name`.
struct Location: RowDecodable, Hashable, Sendable {
    let id: Int
    let name: String

    /// The primary 200 × 200 area map (`Loc_%02d_1`).
    var primaryMapName: String {
        String(format: "Loc_%02d_1", id)
    }

    /// Optional secondary 200 × 200 area map (`Loc_%02d_2`), such as sub-level or underground maps.
    var secondaryMapName: String {
        String(format: "Loc_%02d_2", id)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Loc_ID")
        name = try row.string("Loc_Name")
    }
}

/// Queries for `ID_Loc_Name`.
enum LocationQuery {
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Location] {
        try await database.fetch(Location.self, select(language) + " WHERE Loc_ID > 0 ORDER BY Loc_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Location? {
        guard id > 0 else { return nil }
        return try await database.fetchFirst(Location.self, select(language) + " WHERE Loc_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        "SELECT Loc_ID, \(language.column("Loc_Name_")) AS Loc_Name FROM ID_Loc_Name"
    }
}

/// A gathering rank (`ID_Rank`: Low, High, Master).
struct GatheringRank: Hashable, Sendable {
    let id: Int
    let name: String
}

/// An item gathered at a location (`DB_ItmtoLoc`).
struct GatheringItem: RowDecodable, Hashable, Sendable {
    let id: Int
    let rankID: Int
    let itemID: Int
    let itemIcon: Int
    let itemColor: Int
    let itemName: String
    let rarity: Int

    var itemIconName: String {
        ItemQuery.iconName(icon: itemIcon, color: itemColor)
    }

    func detailRow(index: Int) -> DetailRow {
        DetailRow(
            index: index,
            values: [
                .icon(itemIconName, itemName),
                .number(rarity),
            ],
            links: [0 : Destination(module: .item, entryID: itemID)]
        )
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("ID")
        rankID = try row.int("Rank_ID")
        itemID = try row.int("Itm_ID")
        itemIcon = try row.int("Icon")
        itemColor = try row.int("Color")
        itemName = try row.string("Itm_Name")
        rarity = try row.int("Rare")
    }
}

/// Queries for `DB_ItmtoLoc` and quests taking place at a location.
enum GatheringQuery {
    static let columns: [DetailColumn] = [
        .name("Item", title: String(localized: "Item", table: "Dex"), width: 220),
        .number("Rare", title: String(localized: "Rare", table: "Dex")),
    ]

    static let questColumns: [DetailColumn] = [
        .name("Quest", title: String(localized: "Quest", table: "Dex")),
        .text("Level", title: String(localized: "Level", table: "Dex"), width: 96),
        .text("Type", title: String(localized: "TypeLabel", table: "Dex"), width: 100),
    ]

    static func ranks(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [GatheringRank] {
        try await database.rows(
            "SELECT Rank_ID, \(language.column("Rank_")) AS Rank FROM ID_Rank WHERE Rank_ID > 0 ORDER BY Rank_ID"
        ).map { row throws(DatabaseError) in
            GatheringRank(id: try row.int("Rank_ID"), name: try row.string("Rank"))
        }
    }

    static func items(
        at locationID: Int,
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [GatheringItem] {
        try await database.fetch(GatheringItem.self, """
            SELECT A.ID, A.Rank_ID, A.Itm_ID, I.Icon, I.Color, I.Rare, B.\(language.column("Itm_Name_")) AS Itm_Name
            FROM DB_ItmtoLoc AS A
            JOIN DB_Itm AS I ON A.Itm_ID = I.Itm_ID
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.Loc_ID = ?
            ORDER BY A.Rank_ID, A.ID
            """, [SQLValue(locationID)])
    }

    static func rows(of items: [GatheringItem], rankID: Int, searchText: String = "") -> [DetailRow] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return items
            .filter {
                $0.rankID == rankID
                    && (query.isEmpty || $0.itemName.localizedStandardContains(query))
            }
            .enumerated()
            .map { $1.detailRow(index: $0) }
    }

    static func questRows(
        at locationID: Int,
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [DetailRow] {
        func col(_ prefix: String) -> String { language.column(prefix) }
        return try await database.rows("""
            SELECT A.Qst_ID, A.Qst_Type_ID, B.\(col("Qst_Name_")) AS Qst_Name,
                   C.\(col("Qst_Lv_")) AS Qst_Lv, D.\(col("Qst_Type_")) AS Qst_Type
            FROM DB_Qst AS A
            JOIN ID_Qst_Name AS B ON A.Qst_ID = B.Qst_ID
            JOIN ID_Qst_Lv AS C ON A.Qst_Lv_ID = C.Qst_Lv_ID
            JOIN ID_Qst_Type AS D ON A.Qst_Type_ID = D.Qst_Type_ID
            WHERE A.Loc_ID = ?
            ORDER BY A.Qst_Lv_ID, A.Qst_ID
            """, [SQLValue(locationID)]).enumerated().map { index, row throws(DatabaseError) in
            DetailRow(
                index: index,
                values: [
                    .icon("QstType_\(try row.int("Qst_Type_ID"))", try row.string("Qst_Name")),
                    .text(try row.string("Qst_Lv")),
                    .text(try row.string("Qst_Type")),
                ],
                links: [0 : Destination(module: .quest, entryID: try row.int("Qst_ID"))]
            )
        }
    }
}
