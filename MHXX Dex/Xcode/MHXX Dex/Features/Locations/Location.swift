//
//  Location.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import Foundation

/// A hunting location from `ID_Loc_Name`.
nonisolated struct Location: RowDecodable, Identifiable, Hashable {
    let id: Int
    let name: String

    /// The Windows app's 27 location radios cover IDs 1–27; 28–35 are the quests' day and night variants.
    static let maximumListedID = 27

    /// The 128 × 128 area map.
    var mapName: String {
        String(format: "Loc_%02d", id)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Loc_ID")
        name = try row.string("Loc_Name")
    }

    /// The locations of the gathering form's radios (form `z`).
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Location] {
        try await database.query(
            select(language) + " WHERE Loc_ID BETWEEN 1 AND ? ORDER BY Loc_ID",
            [SQLValue(maximumListedID)]
        )
    }

    static func find(_ id: Location.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Location? {
        try await database.queryFirst(select(language) + " WHERE Loc_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        "SELECT Loc_ID, \(language.column(prefix: "Loc_Name_")) AS Loc_Name FROM ID_Loc_Name"
    }
}

/// The ranks of the gathering form's three grids. `DB_ItmtoLoc` has only these.
nonisolated enum GatheringRank: Int, CaseIterable, Identifiable, Sendable {
    case low = 1
    case high = 2
    case g = 3

    var id: Int { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .low: LocalizedStringResource("LowRank", table: "Dex")
        case .high: LocalizedStringResource("HighRank", table: "Dex")
        case .g: LocalizedStringResource("GRank", table: "Dex")
        }
    }
}

/// One gathering point item (`DB_ItmtoLoc`).
nonisolated struct GatheringItem: RowDecodable, Identifiable, Hashable {
    let id: Int
    /// `ID_Rank` 1–3 (`GatheringRank`).
    let rankID: Int
    /// `ID_Loc_Ara`: −1 is the secret area, 0 the base camp, 1–12 the numbered areas.
    let areaID: Int
    let area: String
    let itemID: Item.ID
    let itemName: String
    /// `ID_Loc_GetType` 1–4: gathering, fishing, mining or bug-catching.
    let gatherTypeID: Int

    var itemIconName: String {
        String(format: "Itm_%04d", itemID)
    }

    var gatherTypeIconName: String {
        "Itm_GetType_\(gatherTypeID)"
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("ID")
        rankID = try row.int("Rank_ID")
        areaID = try row.int("Loc_Ara_ID")
        area = try row.string("Loc_Ara")
        itemID = try row.int("Itm_ID")
        itemName = try row.string("Itm_Name")
        gatherTypeID = try row.int("Loc_GetType_ID")
    }

    /// Every rank's items at a location, ordered by `ID`.
    ///
    /// Form `z` runs one query per rank grid: `Loc_ID = n AND Rank_ID = r ORDER BY ID`, plus
    /// `Loc_Ara_ID` and `Loc_GetType_ID` clauses from its two combo boxes. The port loads the
    /// location once and applies the rank, area and type in memory (`GatheringFilter`).
    static func all(at locationID: Location.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [GatheringItem] {
        try await database.query("""
            SELECT A.ID, A.Rank_ID, A.Loc_Ara_ID, B.\(language.column(prefix: "Loc_Ara_")) AS Loc_Ara,
                   A.Itm_ID, C.\(language.column(prefix: "Itm_Name_")) AS Itm_Name, A.Loc_GetType_ID
            FROM DB_ItmtoLoc AS A
            JOIN ID_Loc_Ara AS B ON A.Loc_Ara_ID = B.Loc_Ara_ID
            JOIN ID_Itm_Name AS C ON A.Itm_ID = C.Itm_ID
            WHERE A.Loc_ID = ?
            ORDER BY A.ID
            """, [SQLValue(locationID)])
    }

    /// Groups items by area, keeping the order in which each area first appears.
    static func grouped(_ items: [GatheringItem]) -> [(area: String, items: [GatheringItem])] {
        var groups: [(area: String, items: [GatheringItem])] = []
        for item in items {
            if let index = groups.firstIndex(where: { $0.area == item.area }) {
                groups[index].items.append(item)
            } else {
                groups.append((item.area, [item]))
            }
        }
        return groups
    }
}

/// The gathering form's rank grid and its two combo boxes.
nonisolated struct GatheringFilter: Hashable, Sendable {
    var rank: GatheringRank = .low
    /// `nil` is every area.
    var areaID: Int?
    /// `nil` is every gather type.
    var gatherTypeID: Int?

    var isFiltering: Bool {
        areaID != nil || gatherTypeID != nil
    }

    func matches(_ item: GatheringItem) -> Bool {
        item.rankID == rank.rawValue
            && (areaID == nil || item.areaID == areaID)
            && (gatherTypeID == nil || item.gatherTypeID == gatherTypeID)
    }
}

/// The options of the gathering form's combo boxes, which list every row of their table.
struct GatheringFilterOptions: Sendable {
    var areas: [FilterOption<Int>] = []
    var gatherTypes: [FilterOption<Int>] = []

    static func load(in database: Database, language: GameLanguage) async throws(DatabaseError) -> GatheringFilterOptions {
        func options(_ sql: String, iconPrefix: String? = nil) async throws(DatabaseError) -> [FilterOption<Int>] {
            try await database.rows(sql).map { row throws(DatabaseError) in
                let id = try row.int("ID")
                return FilterOption(id: id, title: try row.string("Name"), iconName: iconPrefix.map { "\($0)\(id)" })
            }
        }
        var result = GatheringFilterOptions()
        result.areas = try await options(
            "SELECT Loc_Ara_ID AS ID, \(language.column(prefix: "Loc_Ara_")) AS Name FROM ID_Loc_Ara ORDER BY Loc_Ara_ID"
        )
        // −1 is the "---" placeholder row.
        result.gatherTypes = try await options(
            "SELECT Loc_GetType_ID AS ID, \(language.column(prefix: "Loc_GetType_")) AS Name FROM ID_Loc_GetType WHERE Loc_GetType_ID > 0 ORDER BY Loc_GetType_ID",
            iconPrefix: "Itm_GetType_"
        )
        return result
    }
}
