//
//  Location.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation

/// A hunting location from `ID_Loc_Name` (`1–14`).
struct Location: RowDecodable, Hashable, Sendable {
    let id: Int
    let name: String

    /// `ID_Loc_Name` 1–14 are the base hunting locations (`15–30` are Day/Night quest variants).
    static let lastListedID = 14

    /// The area map image (`Loc_01`…`Loc_14`).
    var mapName: String {
        String(format: "Loc_%02d", id)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Loc_ID")
        name = try row.string("Loc_Name")
    }
}

/// Maps between MH3G's base locations (`1–14`) and Day/Night quest location variants (`15–30`).
enum LocationMapping {
    /// Returns the base location ID (`1–14`) for any `ID_Loc_Name` entry, including Day/Night quest variants (`15–30`).
    static func baseLocationID(for locationID: Int) -> Int? {
        switch locationID {
        case 1...Location.lastListedID: locationID
        case 15, 16: 2
        case 17, 18: 3
        case 19, 20: 4
        case 21, 22: 5
        case 23, 24: 6
        case 25, 26: 7
        case 27, 28: 8
        case 29, 30: 10
        default: nil
        }
    }

    /// Returns all `DB_Qst.Loc_ID` values belonging to a base location (`1–14`), including its Day/Night variants.
    static func questLocationIDs(for baseLocationID: Int) -> [Int] {
        switch baseLocationID {
        case 2: [2, 15, 16]
        case 3: [3, 17, 18]
        case 4: [4, 19, 20]
        case 5: [5, 21, 22]
        case 6: [6, 23, 24]
        case 7: [7, 25, 26]
        case 8: [8, 27, 28]
        case 10: [10, 29, 30]
        default: [baseLocationID]
        }
    }
}

/// Queries for `ID_Loc_Name`, `DB_ItmtoLoc`, location quests, and Veggie Elder trades.
enum LocationQueries {
    static let questColumns: [DetailColumn] = [
        .name("Quest", title: String(localized: "Quest", table: "Dex"), width: 220),
        .text("Level", title: String(localized: "Level", table: "Dex"), width: 70),
        .text("Type", title: String(localized: "TypeLabel", table: "Dex"), width: 100),
        .text("Location", title: String(localized: "Location", table: "Dex"), width: 110),
    ]

    static let veggieElderColumns: [DetailColumn] = [
        .name("Give", title: String(localized: "Give"), width: 180),
        .name("Receive", title: String(localized: "Receive"), width: 180),
        .number("Pct", title: String(localized: "Probability", table: "Dex"), width: 64),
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
        func options(_ sql: String) async throws(DatabaseError) -> [FilterGroup.Option] {
            try await database.rows(sql).map { row throws(DatabaseError) in
                FilterGroup.Option(value: try row.int("ID"), title: try row.string("Name"))
            }
        }
        return GatheringFilterOptions(
            areas: try await options("SELECT Loc_Ara_ID AS ID, \(language.column("Loc_Ara_")) AS Name FROM ID_Loc_Ara ORDER BY Loc_Ara_ID"),
            types: try await options("SELECT Loc_GetType_ID AS ID, \(language.column("Loc_GetType_")) AS Name FROM ID_Loc_GetType WHERE Loc_GetType_ID > 0 ORDER BY Loc_GetType_ID")
        )
    }

    static func quests(at locationID: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [DetailRow] {
        let ids = LocationMapping.questLocationIDs(for: locationID).map(String.init).joined(separator: ", ")
        return try await database.rows("""
            SELECT A.Qst_ID, B.\(language.column("Qst_Name_")) AS Qst_Name,
                   C.\(language.column("Qst_Lv_")) AS Qst_Lv,
                   A.Qst_Type_ID, D.\(language.column("Qst_Type_")) AS Qst_Type,
                   E.\(language.column("Loc_Name_")) AS Loc_Name
            FROM DB_Qst AS A
            JOIN ID_Qst_Name AS B ON A.Qst_ID = B.Qst_ID
            JOIN ID_Qst_Lv AS C ON A.Qst_Lv_ID = C.Qst_Lv_ID
            JOIN ID_Qst_Type AS D ON A.Qst_Type_ID = D.Qst_Type_ID
            JOIN ID_Loc_Name AS E ON A.Loc_ID = E.Loc_ID
            WHERE A.Loc_ID IN (\(ids)) ORDER BY A.Qst_ID
            """).enumerated().map { index, row throws(DatabaseError) in
            let questID = try row.int("Qst_ID")
            let typeID = try row.int("Qst_Type_ID")
            return DetailRow(
                index: index,
                values: [
                    .icon("Qst_Type_\(typeID)", try row.string("Qst_Name")),
                    .text(try row.string("Qst_Lv")),
                    .text(try row.string("Qst_Type")),
                    .text(try row.string("Loc_Name")),
                ],
                links: [0 : Destination(module: .quest, entryID: questID)]
            )
        }
    }

    static func veggieElderTrades(at locationID: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [DetailRow] {
        try await database.rows("""
            SELECT A.ItmOut_ID, B.\(language.column("Itm_Name_")) AS Out_Name,
                   A.ItmIn_ID, C.\(language.column("Itm_Name_")) AS In_Name,
                   A.Pct
            FROM DB_ItmtoVet AS A
            JOIN ID_Itm_Name AS B ON A.ItmOut_ID = B.Itm_ID
            JOIN ID_Itm_Name AS C ON A.ItmIn_ID = C.Itm_ID
            WHERE A.Loc_ID = ? ORDER BY A.Vet_ID
            """, [SQLValue(locationID)]).enumerated().map { index, row throws(DatabaseError) in
            let outID = try row.int("ItmOut_ID")
            let inID = try row.int("ItmIn_ID")
            return DetailRow(
                index: index,
                values: [
                    .icon(String(format: "Itm_%04d", outID), try row.string("Out_Name")),
                    .icon(String(format: "Itm_%04d", inID), try row.string("In_Name")),
                    .percent(try row.double("Pct")),
                ],
                links: [
                    0 : Destination(module: .item, entryID: outID),
                    1 : Destination(module: .item, entryID: inID),
                ]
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
            values: [.text(area), .icon(String(format: "Itm_%04d", itemID), itemName), .text(type)],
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
