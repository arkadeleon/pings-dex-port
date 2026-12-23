//
//  Location.swift
//  MH4G Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation

/// A hunting location from `ID_Loc_Name` (`1–20`).
struct Location: RowDecodable, Hashable, Sendable {
    let id: Int
    let name: String

    /// `ID_Loc_Name` 1–20 are the MH4G hunting and quest locations (`21–24` are unused legacy names).
    static let lastListedID = 20

    /// The area map image (`Loc_01`…`Loc_19`; `20` Everwood has no fixed map).
    var mapName: String {
        String(format: "Loc_%02d", id)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Loc_ID")
        name = try row.string("Loc_Name")
    }
}

/// Queries for `ID_Loc_Name`, `DB_ItmtoLoc` and location quests.
enum LocationQueries {
    static let questColumns: [DetailColumn] = [
        .name("Quest", title: String(localized: "Quest", table: "Dex"), width: 220),
        .text("Level", title: String(localized: "Level", table: "Dex"), width: 70),
        .text("Type", title: String(localized: "TypeLabel", table: "Dex"), width: 110),
    ]

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Location] {
        try await database.fetch(
            Location.self,
            select(language) + " WHERE Loc_ID BETWEEN 1 AND ? ORDER BY Loc_ID",
            [SQLValue(Location.lastListedID)]
        )
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Location? {
        guard (1...Location.lastListedID).contains(id) else { return nil }
        return try await database.fetchFirst(Location.self, select(language) + " WHERE Loc_ID = ?", [SQLValue(id)])
    }

    static func gatheringItems(at locationID: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [GatheringItem] {
        try await database.fetch(GatheringItem.self, """
            SELECT A.ID, A.Rank_ID, A.Loc_Ara_ID, B.\(language.column("Loc_Ara_")) AS Loc_Ara,
                   A.Itm_ID, C.\(language.column("Itm_Name_")) AS Itm_Name,
                   A.Loc_GetType_ID, D.\(language.column("Loc_GetType_")) AS Loc_GetType
            FROM DB_ItmtoLoc AS A
            JOIN ID_Loc_Ara AS B ON A.Loc_Ara_ID = B.Loc_Ara_ID
            JOIN ID_Itm_Name AS C ON A.Itm_ID = C.Itm_ID
            JOIN ID_Loc_GetType AS D ON A.Loc_GetType_ID = D.Loc_GetType_ID
            WHERE A.Loc_ID = ? ORDER BY A.ID
            """, [SQLValue(locationID)])
    }

    static func gatheringFilterOptions(in database: Database, language: GameLanguage) async throws(DatabaseError) -> GatheringFilterOptions {
        func options(_ sql: String, icon: ((Int) -> String)? = nil) async throws(DatabaseError) -> [FilterGroup.Option] {
            try await database.rows(sql).map { row throws(DatabaseError) in
                let id = try row.int("ID")
                return FilterGroup.Option(value: id, title: try row.string("Name"), iconName: icon?(id))
            }
        }
        return GatheringFilterOptions(
            areas: try await options("SELECT Loc_Ara_ID AS ID, \(language.column("Loc_Ara_")) AS Name FROM ID_Loc_Ara ORDER BY Loc_Ara_ID"),
            types: try await options(
                "SELECT Loc_GetType_ID AS ID, \(language.column("Loc_GetType_")) AS Name FROM ID_Loc_GetType WHERE Loc_GetType_ID > 0 ORDER BY Loc_GetType_ID",
                icon: { "Itm_GetType_\($0)" }
            )
        )
    }

    static func quests(at locationID: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [DetailRow] {
        try await database.rows("""
            SELECT A.Qst_ID, B.\(language.column("Qst_Name_")) AS Qst_Name,
                   C.\(language.column("Qst_Lv_")) AS Qst_Lv,
                   A.Qst_Type_ID, D.\(language.column("Qst_Type_")) AS Qst_Type
            FROM DB_Qst AS A
            JOIN ID_Qst_Name AS B ON A.Qst_ID = B.Qst_ID
            JOIN ID_Qst_Lv AS C ON A.Qst_Lv_ID = C.Qst_Lv_ID
            JOIN ID_Qst_Type AS D ON A.Qst_Type_ID = D.Qst_Type_ID
            WHERE A.Loc_ID = ? ORDER BY A.Qst_ID
            """, [SQLValue(locationID)]).enumerated().map { index, row throws(DatabaseError) in
            let questID = try row.int("Qst_ID")
            let typeID = try row.int("Qst_Type_ID")
            return DetailRow(
                index: index,
                values: [
                    .icon("Qst_Type_\(typeID)", try row.string("Qst_Name")),
                    .text(try row.string("Qst_Lv")),
                    .text(try row.string("Qst_Type")),
                ],
                links: [0 : Destination(module: .quest, entryID: questID)]
            )
        }
    }

    private static func select(_ language: GameLanguage) -> String {
        "SELECT Loc_ID, \(language.column("Loc_Name_")) AS Loc_Name FROM ID_Loc_Name"
    }
}

/// The ranks of gathering tables (`DB_ItmtoLoc.Rank_ID`).
enum GatheringRank: Int, CaseIterable, Sendable {
    case low = 1
    case high = 2
    case g = 3

    var title: String {
        switch self {
        case .low: String(localized: "LowRank", table: "Dex")
        case .high: String(localized: "HighRank", table: "Dex")
        case .g: String(localized: "GRank", table: "Dex")
        }
    }
}

/// An item at a gathering point (`DB_ItmtoLoc`).
struct GatheringItem: RowDecodable, Hashable, Sendable {
    let id: Int
    let rank: Int
    /// `ID_Loc_Ara`: `-1` Secret, `0` Camp, `1–12` numbered areas.
    let areaID: Int
    let area: String
    let itemID: Int
    let itemName: String
    /// `ID_Loc_GetType` 1–4: Gathering, Fishing, Mining, Bug-Catching.
    let typeID: Int
    let type: String

    init(row: Row) throws(DatabaseError) {
        id = try row.int("ID")
        rank = try row.int("Rank_ID")
        areaID = try row.int("Loc_Ara_ID")
        area = try row.string("Loc_Ara")
        itemID = try row.int("Itm_ID")
        itemName = try row.string("Itm_Name")
        typeID = try row.int("Loc_GetType_ID")
        type = try row.string("Loc_GetType")
    }

    func detailRow(index: Int) -> DetailRow {
        DetailRow(
            index: index,
            values: [.text(area), .icon(String(format: "Itm_%04d", itemID), itemName), .icon("Itm_GetType_\(typeID)", type)],
            links: [1 : Destination(module: .item, entryID: itemID)]
        )
    }
}

/// Filtering and column metadata for gathering tables.
enum GatheringTable {
    static let columns: [DetailColumn] = [
        .text("Area", title: String(localized: "Area", table: "Dex"), width: 90),
        .name("Item", title: String(localized: "Item", table: "Dex"), width: 200),
        .text("Type", title: String(localized: "TypeLabel", table: "Dex"), width: 130),
    ]

    static func rows(of items: [GatheringItem], rank: GatheringRank, areaID: Int?, typeID: Int?, searchText: String = "") -> [DetailRow] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return items
            .filter {
                $0.rank == rank.rawValue
                    && (areaID == nil || $0.areaID == areaID)
                    && (typeID == nil || $0.typeID == typeID)
                    && (query.isEmpty || $0.itemName.localizedStandardContains(query))
            }
            .enumerated()
            .map { $1.detailRow(index: $0) }
    }
}

/// Options for the gathering area and type pickers.
struct GatheringFilterOptions: Sendable {
    var areas: [FilterGroup.Option]
    var types: [FilterGroup.Option]
}
