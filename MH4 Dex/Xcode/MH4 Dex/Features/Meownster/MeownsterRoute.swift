//
//  MeownsterRoute.swift
//  MH4 Dex
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation

/// A Meownster Hunters expedition route from `DB_FelyTeam`, with its rank, distance,
/// location, monster (if any), encounter probability, and searchable reward names.
struct MeownsterRoute: RowDecodable, Hashable, Sendable {
    let id: Int
    let rankID: Int
    let rank: String
    let distanceID: Int
    let distance: String
    let locationID: Int
    let location: String
    /// Monster ID (> 0), or 0 for a non-monster route.
    let monsterID: Int
    let monsterName: String
    let chance: Double
    /// Comma-separated reward item names for search matching.
    let rewardNames: String

    var monsterIconName: String? {
        monsterID > 0 ? String(format: "Mon_S_%02d", monsterID) : nil
    }

    var displayMonsterName: String {
        monsterID > 0 ? monsterName : "–"
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("FelyTeam_ID")
        rankID = try row.int("Rank_ID")
        rank = try row.string("Rank_Name")
        distanceID = try row.int("Dist_ID")
        distance = try row.string("Dist_Name")
        locationID = try row.int("Loc_ID")
        location = try row.string("Loc_Name")
        monsterID = try row.int("Mon_ID")
        monsterName = try row.string("Mon_Name")
        chance = try row.double("Pct")
        rewardNames = try row.optionalString("Reward_Names") ?? ""
    }

    func matches(_ search: (String) -> Bool) -> Bool {
        search(monsterName) || search(location) || search(distance) || search(rewardNames)
    }
}

enum MeownsterRouteQueries {
    static let sections = [
        DetailSectionSpec(id: "Monster", title: String(localized: "Monster", table: "Dex"), columns: [
            .name("Monster", title: String(localized: "Monster", table: "Dex"), width: 200),
        ], autosaveName: "MeownsterDetail.monster"),
        DetailSectionSpec(id: "Rewards", title: String(localized: "Reward", table: "Dex"), columns: [
            .name("Item", title: String(localized: "Item", table: "Dex"), width: 200),
            .number("Qty", title: String(localized: "Quantity", table: "Dex")),
            .number("Pct", title: String(localized: "Probability", table: "Dex"), width: 60),
        ], autosaveName: "MeownsterDetail.rewards"),
    ]

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [MeownsterRoute] {
        try await database.fetch(MeownsterRoute.self, select(language) + " WHERE A.FelyTeam_ID > 0 ORDER BY A.FelyTeam_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> MeownsterRoute? {
        try await database.fetchFirst(MeownsterRoute.self, select(language) + " WHERE A.FelyTeam_ID = ?", [SQLValue(id)])
    }

    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let route = try await find(id, in: database, language: language) else { return nil }
        let title = route.monsterID > 0 ? route.monsterName : route.location
        var detail = EntryDetail(iconName: route.monsterIconName, title: title)
        detail.badges = [route.rank, route.distance, route.location]
        detail.stats = [
            (String(localized: "Rank"), route.rank),
            (String(localized: "Distance", table: "Dex"), route.distance),
            (String(localized: "Location", table: "Dex"), route.location),
            (String(localized: "Probability", table: "Dex"), NumberText.percentOrDash(route.chance)),
        ]
        if route.monsterID > 0, let iconName = route.monsterIconName {
            detail.rows["Monster"] = [
                DetailRow(
                    index: 0,
                    values: [.icon(iconName, route.monsterName)],
                    links: [0 : Destination(module: .monster, entryID: route.monsterID)]
                ),
            ]
        }
        detail.rows["Rewards"] = try await database.rows("""
            SELECT A.Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, A.Qty, A.Pct
            FROM DB_ItmtoFelyTeam AS A
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.FelyTeam_ID = ? ORDER BY A.ID
            """, [SQLValue(id)]).enumerated().map { index, row throws(DatabaseError) in
            let itemID = try row.int("Itm_ID")
            return DetailRow(
                index: index,
                values: [
                    .icon(String(format: "Itm_%04d", itemID), try row.string("Itm_Name")),
                    .number(try row.int("Qty")),
                    .percent(try row.double("Pct")),
                ],
                links: [0 : Destination(module: .item, entryID: itemID)]
            )
        }
        return detail
    }

    static func filterOptions(
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> (ranks: [FilterGroup.Option], distances: [FilterGroup.Option], locations: [FilterGroup.Option]) {
        let ranks = try await database.rows("""
            SELECT DISTINCT A.Rank_ID AS ID, B.\(language.column("Rank_")) AS Name
            FROM DB_FelyTeam AS A
            JOIN ID_Rank AS B ON A.Rank_ID = B.Rank_ID
            ORDER BY A.Rank_ID
            """).map { row throws(DatabaseError) in
            FilterGroup.Option(value: try row.int("ID"), title: try row.string("Name"))
        }
        let distances = try await database.rows("""
            SELECT FelyTeam_Dist_ID AS ID, \(language.column("FelyTeam_Dist_")) AS Name
            FROM ID_FelyTeam_Dist
            WHERE FelyTeam_Dist_ID > 0
            ORDER BY FelyTeam_Dist_ID
            """).map { row throws(DatabaseError) in
            FilterGroup.Option(value: try row.int("ID"), title: try row.string("Name"))
        }
        let locations = try await database.rows("""
            SELECT DISTINCT A.Loc_ID AS ID, B.\(language.column("Loc_Name_")) AS Name
            FROM DB_FelyTeam AS A
            JOIN ID_Loc_Name AS B ON A.Loc_ID = B.Loc_ID
            ORDER BY A.Loc_ID
            """).map { row throws(DatabaseError) in
            FilterGroup.Option(value: try row.int("ID"), title: try row.string("Name"))
        }
        return (ranks, distances, locations)
    }

    private static func select(_ language: GameLanguage) -> String {
        let itemName = language.column("Itm_Name_")
        return """
        SELECT A.FelyTeam_ID, A.Rank_ID, R.\(language.column("Rank_")) AS Rank_Name,
               A.Dist_ID, D.\(language.column("FelyTeam_Dist_")) AS Dist_Name,
               A.Loc_ID, L.\(language.column("Loc_Name_")) AS Loc_Name,
               A.Mon_ID, M.\(language.column("Mon_Name_")) AS Mon_Name, A.Pct,
               (SELECT group_concat(I.\(itemName), ', ')
                FROM DB_ItmtoFelyTeam AS T
                JOIN ID_Itm_Name AS I ON T.Itm_ID = I.Itm_ID
                WHERE T.FelyTeam_ID = A.FelyTeam_ID) AS Reward_Names
        FROM DB_FelyTeam AS A
        JOIN ID_Rank AS R ON A.Rank_ID = R.Rank_ID
        JOIN ID_FelyTeam_Dist AS D ON A.Dist_ID = D.FelyTeam_Dist_ID
        JOIN ID_Loc_Name AS L ON A.Loc_ID = L.Loc_ID
        JOIN ID_Mon_Name AS M ON A.Mon_ID = M.Mon_ID
        """
    }
}

/// Filters for Meownster Hunters routes: rank, distance, and location.
@MainActor
final class MeownsterFilters {
    let rank = FilterGroup(title: String(localized: "Rank"), kind: .popUp, options: [], sortsByName: false)
    let distance = FilterGroup(title: String(localized: "Distance", table: "Dex"), kind: .popUp, options: [], sortsByName: false)
    let location = FilterGroup(title: String(localized: "Location", table: "Dex"), kind: .popUp, options: [], sortsByName: true)

    var groups: [FilterGroup] {
        [rank, distance, location]
    }

    func setOptions(ranks: [FilterGroup.Option], distances: [FilterGroup.Option], locations: [FilterGroup.Option]) {
        rank.options = ranks
        distance.options = distances
        location.options = locations
    }

    func matches(_ route: MeownsterRoute) -> Bool {
        rank.matches(route.rankID) && distance.matches(route.distanceID) && location.matches(route.locationID)
    }
}
