//
//  MeownsterReward.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/20.
//

import DexAppKit
import Foundation

/// A Meownster Hunters reward from form `b`'s query: `DB_ItmtoPeliTeam` with its zone, rank and
/// item names, in `PeliTeam_ID` order.
nonisolated struct MeownsterReward: RowDecodable, Hashable, Sendable {
    let id: Int
    /// `ID_PeliTeam_Zone` 1–6, or −1 for none ("---").
    let zoneID: Int
    let zone: String
    /// `ID_Rank` 1–3.
    let rankID: Int
    let rank: String
    /// What the expedition targets: a monster (1–129, `Mon_S_nnn`), one of 10 unnamed
    /// gathering pictures (901–910, `PeliTeam_9nn`), or nothing (−1, −2).
    let icon: Int
    let itemID: Int
    let itemName: String
    let quantity: Int
    /// 0–1.
    let chance: Double
    /// Localized target name for VoiceOver and tooltips, populated by `all(in:language:)`.
    var targetName: String?

    /// The last ID form `b` treats as a monster (`ᜈ.᜗`, also the monster list's end).
    static let lastMonsterIcon = 129

    var isMonster: Bool {
        (1...Self.lastMonsterIcon).contains(icon)
    }

    var iconName: String? {
        if isMonster {
            return String(format: "Mon_S_%03d", icon)
        }
        return icon > 900 ? "PeliTeam_\(icon)" : nil
    }

    var itemIconName: String {
        String(format: "Itm_%04d", itemID)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("PeliTeam_ID")
        zoneID = try row.int("Zone_ID")
        zone = try row.string("Zone")
        rankID = try row.int("Rank_ID")
        rank = try row.string("Rank")
        icon = try row.int("Icon")
        itemID = try row.int("Itm_ID")
        itemName = try row.string("Itm_Name")
        quantity = try row.int("Qty")
        chance = try row.double("Pct")
    }

    /// Form `b`'s query with every box checked and no item search; `MeownsterFilters` applies
    /// those in memory.
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [MeownsterReward] {
        var rewards = try await database.fetch(MeownsterReward.self, select(language) + " WHERE A.PeliTeam_ID > 0 ORDER BY A.PeliTeam_ID")
        var names: [Int: String] = [:]
        for row in try await database.rows("SELECT Mon_ID, \(language.column("Mon_Name_")) AS Mon_Name FROM ID_Mon_Name") {
            names[try row.int("Mon_ID")] = try row.string("Mon_Name")
        }
        for index in rewards.indices {
            let reward = rewards[index]
            if reward.isMonster {
                rewards[index].targetName = names[reward.icon]
            } else if reward.icon > 900 {
                rewards[index].targetName = String(localized: "Gathering Target \(reward.icon - 900)")
            }
        }
        return rewards
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> MeownsterReward? {
        try await database.fetchFirst(MeownsterReward.self, select(language) + " WHERE A.PeliTeam_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.PeliTeam_ID, A.Zone_ID, C.\(language.column("PeliTeam_Zone_")) AS Zone, A.Rank_ID, B.\(language.column("Rank_")) AS Rank,
               Icon, A.Itm_ID, D.\(language.column("Itm_Name_")) AS Itm_Name, Qty, Pct
        FROM DB_ItmtoPeliTeam AS A
        JOIN ID_Rank AS B ON A.Rank_ID = B.Rank_ID
        JOIN ID_PeliTeam_Zone AS C ON A.Zone_ID = C.PeliTeam_Zone_ID
        JOIN ID_Itm_Name AS D ON A.Itm_ID = D.Itm_ID
        """
    }

    // MARK: Detail

    static let sections = [
        DetailSectionSpec(id: "Rewards", title: String(localized: "Rewards for This Target"), columns: [
            .name("Item", title: String(localized: "Item", table: "Dex"), width: 200),
            .number("Qty", title: String(localized: "Quantity", table: "Dex")),
            .number("Pct", title: String(localized: "Probability", table: "Dex"), width: 64),
        ], autosaveName: "MeownsterDetail.rewards"),
    ]

    /// The selected reward's target, its zone and rank, and every reward the exe's grid lists
    /// for the same zone, rank and target. Form `b` has no detail panel; its grid's item cell
    /// opens the item and a monster icon opens the monster, which the port keeps as links.
    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let reward = try await find(id, in: database, language: language) else { return nil }
        var detail = EntryDetail(iconName: reward.itemIconName, title: reward.itemName)
        detail.badges = [reward.zone, reward.rank].filter { $0 != "---" }
        var target = String(localized: "None")
        if reward.isMonster {
            target = try await database.rows(
                "SELECT \(language.column("Mon_Name_")) AS Name FROM ID_Mon_Name WHERE Mon_ID = ?", [SQLValue(reward.icon)]
            ).first?.string("Name") ?? ""
            detail.statLinks[0] = Destination(module: .monster, entryID: reward.icon)
        } else if reward.icon > 900 {
            target = String(localized: "Gathering Target \(reward.icon - 900)")
        }
        detail.stats = [
            (String(localized: "Target"), target),
            (String(localized: "Quantity", table: "Dex"), String(reward.quantity)),
            (String(localized: "Probability", table: "Dex"), NumberText.percentOrDash(reward.chance)),
        ]
        detail.rows["Rewards"] = try await database.rows("""
            SELECT A.PeliTeam_ID, A.Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, Qty, Pct
            FROM DB_ItmtoPeliTeam AS A JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.Zone_ID = ? AND A.Rank_ID = ? AND A.Icon = ? ORDER BY A.PeliTeam_ID
            """, [SQLValue(reward.zoneID), SQLValue(reward.rankID), SQLValue(reward.icon)]).enumerated().map { index, row throws(DatabaseError) in
            let itemID = try row.int("Itm_ID")
            return DetailRow(
                index: index,
                values: [.icon(String(format: "Itm_%04d", itemID), try row.string("Itm_Name")), .number(try row.int("Qty")), .percent(try row.double("Pct"))],
                links: [0: Destination(module: .item, entryID: itemID)]
            )
        }
        return detail
    }
}

/// Form `b`'s 20 checkboxes, with the meaning of the WHERE clauses its method `ᜁ` builds.
final class MeownsterFilters {
    /// The ten gathering pictures (an unchecked one adds `AND Icon <> 9nn`) and the monster
    /// box (`PeliTeam_000`; unchecked, `AND (Icon < 1 OR Icon > 129)`). Rewards without a
    /// target always show.
    let target = FilterGroup(
        title: String(localized: "Target"),
        kind: .checkboxes,
        options: [FilterGroup.Option(value: 0, title: String(localized: "Monster", table: "Dex"), iconName: "PeliTeam_000", isTitleHidden: true)]
            + (901...910).map { FilterGroup.Option(value: $0, title: String(localized: "Gathering Target \($0 - 900)"), iconName: "PeliTeam_\($0)", isTitleHidden: true) },
        sortsByName: false
    )
    /// `AND Zone_ID <> n`; rewards without a zone (−1) always show.
    let zone = FilterGroup(title: String(localized: "Zone", table: "Dex"), kind: .checkboxes, options: [], sortsByName: false)
    /// `AND Rank_ID <> n`.
    let rank = FilterGroup(title: String(localized: "Level", table: "Dex"), kind: .checkboxes, options: [], sortsByName: false)

    var groups: [FilterGroup] {
        [target, zone, rank]
    }

    func matches(_ reward: MeownsterReward) -> Bool {
        let targetPasses = if reward.isMonster {
            target.selection.contains(0)
        } else if reward.icon > 900 {
            target.selection.contains(reward.icon)
        } else {
            true
        }
        return targetPasses && (reward.zoneID < 1 || zone.selection.contains(reward.zoneID)) && rank.selection.contains(reward.rankID)
    }

    /// Fills the zone and rank boxes with their names in the game language, keeping them all on.
    func setOptions(zones: [FilterGroup.Option], ranks: [FilterGroup.Option]) {
        for (group, options) in [(zone, zones), (rank, ranks)] {
            let wasAll = group.selection.count == group.options.count
            group.options = options
            if wasAll {
                group.selection = Set(options.map(\.value))
            }
        }
    }

    nonisolated static func options(in database: Database, language: GameLanguage) async throws(DatabaseError) -> (zones: [FilterGroup.Option], ranks: [FilterGroup.Option]) {
        func options(_ sql: String) async throws(DatabaseError) -> [FilterGroup.Option] {
            try await database.rows(sql).map { row throws(DatabaseError) in FilterGroup.Option(value: try row.int("ID"), title: try row.string("Name")) }
        }
        return (
            try await options("SELECT PeliTeam_Zone_ID AS ID, \(language.column("PeliTeam_Zone_")) AS Name FROM ID_PeliTeam_Zone WHERE PeliTeam_Zone_ID BETWEEN 1 AND 6 ORDER BY 1"),
            try await options("SELECT Rank_ID AS ID, \(language.column("Rank_")) AS Name FROM ID_Rank WHERE Rank_ID BETWEEN 1 AND 3 ORDER BY 1")
        )
    }
}
