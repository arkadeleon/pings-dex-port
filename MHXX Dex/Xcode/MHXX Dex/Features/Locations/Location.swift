//
//  Location.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/18.
//

import DexAppKit
import Foundation

/// A hunting location, one of form `z`'s 27 radios.
nonisolated struct Location: RowDecodable, Hashable, Sendable {
    let id: Int
    let name: String

    /// The radios cover `ID_Loc_Name` 1–27; 28–35 are the quests' day and night variants of
    /// 1–4.
    static let lastListedID = 27

    /// The 128 × 128 area map.
    var mapName: String {
        String(format: "Loc_%02d", id)
    }

    /// The listed location a quest's `Loc_ID` belongs to: a day or night variant (28–35) is
    /// its location 1–4, as the exe's location filter pairs them.
    static func listedID(for id: Int) -> Int? {
        switch id {
        case 1...lastListedID: id
        case 28...35: (id - 28) / 2 + 1
        default: nil
        }
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Loc_ID")
        name = try row.string("Loc_Name")
    }

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Location] {
        try await database.fetch(Location.self, select(language) + " WHERE Loc_ID BETWEEN 1 AND ? ORDER BY Loc_ID", [SQLValue(lastListedID)])
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Location? {
        guard (1...lastListedID).contains(id) else { return nil }
        return try await database.fetchFirst(Location.self, select(language) + " WHERE Loc_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        "SELECT Loc_ID, \(language.column("Loc_Name_")) AS Loc_Name FROM ID_Loc_Name"
    }
}

/// The ranks of form `z`'s three grids. `DB_ItmtoLoc` has only these.
nonisolated enum GatheringRank: Int, CaseIterable, Sendable {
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
nonisolated struct GatheringItem: RowDecodable, Hashable, Sendable {
    let id: Int
    let rank: Int
    /// `ID_Loc_Ara`: −1 is the secret area, 0 the base camp, 1–12 the numbered areas.
    let areaID: Int
    let area: String
    let itemID: Int
    let itemName: String
    /// `ID_Loc_GetType` 1–4: gathering, fishing, mining or bug-catching.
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

    /// The location's items for every rank, in `ID` order. Form `z` runs a query per rank grid,
    /// `Loc_ID = n AND Rank_ID = r ORDER BY ID` with its combos' `Loc_Ara_ID` and
    /// `Loc_GetType_ID` clauses; the port loads them once and filters in memory.
    static func all(at locationID: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [GatheringItem] {
        try await database.fetch(GatheringItem.self, """
            SELECT A.ID, A.Rank_ID, A.Loc_Ara_ID, B.\(language.column("Loc_Ara_")) AS Loc_Ara, A.Itm_ID, C.\(language.column("Itm_Name_")) AS Itm_Name,
                   A.Loc_GetType_ID, D.\(language.column("Loc_GetType_")) AS Loc_GetType
            FROM DB_ItmtoLoc AS A
            JOIN ID_Loc_Ara AS B ON A.Loc_Ara_ID = B.Loc_Ara_ID
            JOIN ID_Itm_Name AS C ON A.Itm_ID = C.Itm_ID
            JOIN ID_Loc_GetType AS D ON A.Loc_GetType_ID = D.Loc_GetType_ID
            WHERE A.Loc_ID = ? ORDER BY A.ID
            """, [SQLValue(locationID)])
    }

    /// The gathering table: area, item and gathering type, as form `z`'s grids.
    static let columns: [DetailColumn] = [
        .text("Area", title: String(localized: "Area", table: "Dex"), width: 90),
        .name("Item", title: String(localized: "Item", table: "Dex"), width: 200),
        .text("Type", title: String(localized: "TypeLabel", table: "Dex"), width: 130),
    ]

    /// The rows of form `z`'s grid for `rank`, with its area and type combos' clauses (`nil`
    /// is "All") and optional item-name filter, in `ID` order.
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

    func detailRow(index: Int) -> DetailRow {
        DetailRow(
            index: index,
            values: [.text(area), .icon(String(format: "Itm_%04d", itemID), itemName), .icon("Itm_GetType_\(typeID)", type)],
            links: [1: Destination(module: .item, entryID: itemID)]
        )
    }
}

/// The options of form `z`'s area and type combos, which list every row of their tables.
nonisolated struct GatheringFilterOptions: Sendable {
    var areas: [FilterGroup.Option]
    var types: [FilterGroup.Option]

    static func load(in database: Database, language: GameLanguage) async throws(DatabaseError) -> GatheringFilterOptions {
        func options(_ sql: String, icon: ((Int) -> String)? = nil) async throws(DatabaseError) -> [FilterGroup.Option] {
            try await database.rows(sql).map { row throws(DatabaseError) in
                let id = try row.int("ID")
                return FilterGroup.Option(value: id, title: try row.string("Name"), iconName: icon?(id))
            }
        }
        return GatheringFilterOptions(
            areas: try await options("SELECT Loc_Ara_ID AS ID, \(language.column("Loc_Ara_")) AS Name FROM ID_Loc_Ara ORDER BY Loc_Ara_ID"),
            // −1 is the "---" row.
            types: try await options(
                "SELECT Loc_GetType_ID AS ID, \(language.column("Loc_GetType_")) AS Name FROM ID_Loc_GetType WHERE Loc_GetType_ID > 0 ORDER BY Loc_GetType_ID",
                icon: { "Itm_GetType_\($0)" }
            )
        )
    }
}
