//
//  MeowcenariesReward.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation

/// A Meowcenaries expedition reward from `DB_ItmtoPaliTeam`.
struct MeowcenariesReward: RowDecodable, Hashable, Sendable {
    let id: Int
    let locationID: Int
    let location: String
    let rankID: Int
    let rank: String
    /// `PaliTeam_%03d`: 0–10 are gathering/shiny nodes, 12–95 are monster targets.
    let icon: Int
    let itemID: Int
    let itemIcon: Int
    let itemColor: Int
    let itemName: String
    let quantity: Int
    /// 0–1.
    let chance: Double

    var isGatheringTarget: Bool {
        icon <= 10
    }

    var targetIconName: String {
        String(format: "PaliTeam_%03d", icon)
    }

    var itemIconName: String {
        ItemQuery.iconName(icon: itemIcon, color: itemColor)
    }

    var targetAccessibilityLabel: String {
        isGatheringTarget ? String(localized: "Gathering") : String(localized: "Monster", table: "Dex")
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("PaliTeam_ID")
        locationID = try row.int("Loc_ID")
        location = try row.string("Loc_Name")
        rankID = try row.int("Rank_ID")
        rank = try row.string("Rank")
        icon = try row.int("Icon")
        itemID = try row.int("Itm_ID")
        itemIcon = try row.int("ItemIcon")
        itemColor = try row.int("ItemColor")
        itemName = try row.string("Itm_Name")
        quantity = try row.int("Qty")
        chance = try row.double("Pct")
    }
}

/// Queries and detail loader for `DB_ItmtoPaliTeam`.
enum MeowcenariesQuery {
    static let sections: [DetailSectionSpec] = [
        DetailSectionSpec(id: "Rewards", title: String(localized: "Rewards for This Target"), columns: [
            .name("Item", title: String(localized: "Item", table: "Dex"), width: 200),
            .number("Qty", title: String(localized: "Quantity", table: "Dex")),
            .number("Pct", title: String(localized: "Probability", table: "Dex"), width: 64),
        ], autosaveName: "MeowcenariesDetail.rewards"),
    ]

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [MeowcenariesReward] {
        try await database.fetch(MeowcenariesReward.self, select(language) + " ORDER BY A.PaliTeam_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> MeowcenariesReward? {
        try await database.fetchFirst(MeowcenariesReward.self, select(language) + " WHERE A.PaliTeam_ID = ?", [SQLValue(id)])
    }

    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let reward = try await find(id, in: database, language: language) else {
            return nil
        }

        var detail = EntryDetail(
            iconName: reward.itemIconName,
            title: reward.itemName,
            badges: [reward.location, reward.rank],
            stats: [
                (String(localized: "Location", table: "Dex"), reward.location),
                (String(localized: "Target", table: "Dex"), reward.targetAccessibilityLabel),
                (String(localized: "Quantity", table: "Dex"), String(reward.quantity)),
                (String(localized: "Probability", table: "Dex"), NumberText.percentOrDash(reward.chance)),
            ]
        )
        detail.statLinks[0] = Destination(module: .location, entryID: reward.locationID)
        detail.statViews[1] = .icons([reward.targetIconName])
        detail.rows["Rewards"] = try await database.rows("""
            SELECT A.Itm_ID, I.Icon, I.Color, B.\(language.column("Itm_Name_")) AS Itm_Name, A.Qty, A.Pct
            FROM DB_ItmtoPaliTeam AS A
            JOIN DB_Itm AS I ON A.Itm_ID = I.Itm_ID
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.Loc_ID = ? AND A.Rank_ID = ? AND A.Icon = ?
            ORDER BY A.PaliTeam_ID
            """, [SQLValue(reward.locationID), SQLValue(reward.rankID), SQLValue(reward.icon)]).enumerated().map { index, row throws(DatabaseError) in
            let itemID = try row.int("Itm_ID")
            let icon = ItemQuery.iconName(icon: try row.int("Icon"), color: try row.int("Color"))
            return DetailRow(
                index: index,
                values: [
                    .icon(icon, try row.string("Itm_Name")),
                    .number(try row.int("Qty")),
                    .percent(try row.double("Pct")),
                ],
                links: [0 : Destination(module: .item, entryID: itemID)]
            )
        }
        return detail
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.PaliTeam_ID, A.Loc_ID, C.\(language.column("Loc_Name_")) AS Loc_Name,
               A.Rank_ID, B.\(language.column("Rank_")) AS Rank, A.Icon,
               A.Itm_ID, I.Icon AS ItemIcon, I.Color AS ItemColor,
               D.\(language.column("Itm_Name_")) AS Itm_Name, A.Qty, A.Pct
        FROM DB_ItmtoPaliTeam AS A
        JOIN ID_Rank AS B ON A.Rank_ID = B.Rank_ID
        JOIN ID_Loc_Name AS C ON A.Loc_ID = C.Loc_ID
        JOIN DB_Itm AS I ON A.Itm_ID = I.Itm_ID
        JOIN ID_Itm_Name AS D ON A.Itm_ID = D.Itm_ID
        """
    }
}

/// Filters for Meowcenaries rewards: Rank, Target type (Gathering / Monster), and Location.
@MainActor
final class MeowcenariesFilters {
    let rank = FilterGroup(
        title: String(localized: "Rank", table: "Dex"),
        kind: .checkboxes,
        options: [
            FilterGroup.Option(value: 1, title: String(localized: "LowRank", table: "Dex"), iconName: "Rank_1"),
            FilterGroup.Option(value: 2, title: String(localized: "HighRank", table: "Dex"), iconName: "Rank_2"),
            FilterGroup.Option(value: 3, title: String(localized: "Master"), iconName: "Rank_3"),
        ],
        sortsByName: false
    )
    let targetType = FilterGroup(
        title: String(localized: "Target", table: "Dex"),
        kind: .checkboxes,
        options: [
            FilterGroup.Option(value: 0, title: String(localized: "Gathering")),
            FilterGroup.Option(value: 1, title: String(localized: "Monster", table: "Dex")),
        ],
        sortsByName: false
    )
    let location = FilterGroup(title: String(localized: "Location", table: "Dex"), kind: .popUp, options: [], sortsByName: true)

    var groups: [FilterGroup] {
        [rank, targetType, location]
    }

    func matches(_ reward: MeowcenariesReward) -> Bool {
        rank.matches(reward.rankID)
            && targetType.matches(reward.isGatheringTarget ? 0 : 1)
            && location.matches(reward.locationID)
    }

    func setOptions(ranks: [FilterGroup.Option], locations: [FilterGroup.Option]) {
        rank.options = ranks
        location.options = locations
    }
}

/// Queries for localized Meowcenaries filter option lists.
enum MeowcenariesFilterQuery {
    static func load(
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> (ranks: [FilterGroup.Option], locations: [FilterGroup.Option]) {
        let ranks = try await database.rows(
            "SELECT Rank_ID, \(language.column("Rank_")) AS Name FROM ID_Rank WHERE Rank_ID > 0 ORDER BY Rank_ID"
        ).map { row throws(DatabaseError) in
            let id = try row.int("Rank_ID")
            return FilterGroup.Option(value: id, title: try row.string("Name"), iconName: "Rank_\(id)")
        }
        let locations = try await database.rows("""
            SELECT DISTINCT A.Loc_ID, B.\(language.column("Loc_Name_")) AS Name
            FROM DB_ItmtoPaliTeam AS A
            JOIN ID_Loc_Name AS B ON A.Loc_ID = B.Loc_ID
            ORDER BY A.Loc_ID
            """).map { row throws(DatabaseError) in
            FilterGroup.Option(value: try row.int("Loc_ID"), title: try row.string("Name"))
        }
        return (ranks, locations)
    }
}
