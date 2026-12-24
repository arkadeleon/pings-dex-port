//
//  ItemDetail.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import DexAppKit
import Foundation
import MHDexKit

/// The tables of an item's detail: how to get the item, then what it's used for.
///
/// The exe's form `d` has one grid for each but `kinsect`. Each query matches the exe's
/// per-item SELECT in `Tools/sql/u1704.sql`, written as JOINs, with names added for the IDs
/// the exe shows only as icons.
enum ItemDetailSection: String, CaseIterable, Sendable {
    case combination
    case gathering
    case monster
    case quest
    case arenaQuest
    case huntersForHire
    case meownsterHunters
    case veggieElderGet
    case usedInCombination
    case veggieElderTrade
    case weapon
    case armor
    case decoration
    case palicoWeapon
    case palicoArmor
    case kinsect

    var title: String {
        switch self {
        case .combination: String(localized: "Combination")
        case .gathering: String(localized: "Gathering")
        case .monster: String(localized: "Monster Drops")
        case .quest: String(localized: "Quest Rewards")
        case .arenaQuest: String(localized: "Arena Quest Rewards")
        case .huntersForHire: String(localized: "Hunters for Hire Rewards")
        case .meownsterHunters: String(localized: "Meownster Hunters Rewards")
        case .veggieElderGet: String(localized: "Veggie Elder Trades for This")
        case .usedInCombination: String(localized: "Used in Combinations")
        case .veggieElderTrade: String(localized: "Veggie Elder Trades This For")
        case .weapon: String(localized: "Used for Weapons")
        case .armor: String(localized: "Used for Armor")
        case .decoration: String(localized: "Used for Decorations")
        case .palicoWeapon: String(localized: "Used for Palico Weapons")
        case .palicoArmor: String(localized: "Used for Palico Armor")
        case .kinsect: String(localized: "Used for Kinsects")
        }
    }

    /// Names the section's autosaved column layout.
    var autosaveName: String {
        "ItemDetail.\(rawValue)"
    }

    var spec: DetailSectionSpec {
        DetailSectionSpec(id: rawValue, title: title, columns: columns, autosaveName: autosaveName)
    }

    static func loadDetail(
        for itemID: Int,
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> EntryDetail? {
        guard let item = try await Item.find(itemID, in: database, language: language) else {
            return nil
        }
        var rowsBySection: [String : [DetailRow]] = [:]
        for section in ItemDetailSection.allCases {
            rowsBySection[section.rawValue] = try await section.rows(
                itemID: itemID,
                itemName: item.name,
                in: database,
                language: language
            )
        }
        let stats: [(label: String, value: String)] = [
            (String(localized: "Carry"), NumberText.dashForZero(item.carryLimit)),
            (String(localized: "SellPx", table: "Dex"), NumberText.dashForZero(item.sellPrice)),
            (String(localized: "BuyPx", table: "Dex"), NumberText.dashForZero(item.buyPrice)),
        ]
        return EntryDetail(
            iconName: item.iconName,
            title: item.name,
            badges: [BadgeView.rarity(item.rarity)],
            stats: stats,
            rows: rowsBySection
        )
    }

    var columns: [DetailColumn] {
        let quantity = DetailColumn.number("Qty", title: String(localized: "Quantity", table: "Dex"))
        let probability = DetailColumn.number("Prob", title: String(localized: "Probability", table: "Dex"), width: 50)
        let rank = DetailColumn.text("Rank", title: String(localized: "Rank"), width: 60)
        let level = DetailColumn.text("Level", title: String(localized: "Level", table: "Dex"), width: 56)
        let reward = DetailColumn.text("Reward", title: String(localized: "Reward", table: "Dex"), width: 120)
        let location = DetailColumn.text("Location", title: String(localized: "Location", table: "Dex"), width: 110)
        return switch self {
        case .combination: [
            .name("ItemA", title: String(localized: "ItemA", table: "Dex"), width: 160),
            .text("ItemB", title: String(localized: "ItemB", table: "Dex"), width: 140),
            .number("Succ", title: String(localized: "SuccessPercent", table: "Dex"), width: 50),
            .number("Qty", title: String(localized: "Quantity", table: "Dex"), width: 44),
        ]
        case .gathering: [
            .name("Location", title: String(localized: "Location", table: "Dex"), width: 160),
            .text("Area", title: String(localized: "Area", table: "Dex"), width: 60),
            .text("Type", title: String(localized: "TypeLabel", table: "Dex"), width: 110),
            rank,
        ]
        case .monster: [
            .name("Monster", title: String(localized: "Monster", table: "Dex"), width: 160),
            rank,
            .text("Method", title: String(localized: "Method"), width: 110),
            quantity,
            probability,
        ]
        case .quest: [
            .name("Quest", title: String(localized: "Quest", table: "Dex")),
            level,
            reward,
            quantity,
            probability,
        ]
        case .arenaQuest: [
            .name("ArenaQuest", title: String(localized: "ArenaQuest", table: "Dex")),
            quantity,
            probability,
        ]
        case .huntersForHire: [
            .name("Name", title: String(localized: "Name", table: "Dex")),
            level,
            reward,
            quantity,
            probability,
        ]
        case .meownsterHunters: [
            .name("Zone", title: String(localized: "Zone", table: "Dex")),
            rank,
            quantity,
            probability,
        ]
        case .veggieElderGet: [
            .name("ItemIn", title: String(localized: "ItemIn", table: "Dex")),
            location,
            probability,
        ]
        case .usedInCombination: [
            .name("Result", title: String(localized: "Result", table: "Dex"), width: 160),
            .text("ItemB", title: String(localized: "ItemB", table: "Dex"), width: 140),
            .number("Succ", title: String(localized: "SuccessPercent", table: "Dex"), width: 50),
        ]
        case .veggieElderTrade: [
            .name("ItemOut", title: String(localized: "ItemOut", table: "Dex")),
            location,
            probability,
        ]
        case .weapon: [
            .name("Weapon", title: String(localized: "Weapon", table: "Dex")),
            .text("Type", title: String(localized: "TypeLabel", table: "Dex"), width: 80),
            quantity,
        ]
        case .armor: [
            .name("Armor", title: String(localized: "Armor", table: "Dex")),
            quantity,
        ]
        case .decoration: [
            .name("Decoration", title: String(localized: "Jewel", table: "Dex")),
            quantity,
        ]
        case .palicoWeapon: [
            .name("PalicoWeapon", title: String(localized: "FelyneWeapon", table: "Dex")),
            quantity,
        ]
        case .palicoArmor: [
            .name("PalicoArmor", title: String(localized: "FelyneArmor", table: "Dex")),
            quantity,
        ]
        case .kinsect: [
            .name("Kinsect", title: String(localized: "Kinsect", table: "Dex")),
            quantity,
        ]
        }
    }

    /// The section's rows for item `itemID`, in the exe's order.
    func rows(itemID: Int, itemName: String, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [DetailRow] {
        let rows = try await database.rows(sql(language), [SQLValue(itemID)])
        return try rows.enumerated().map { index, row throws(DatabaseError) in
            DetailRow(index: index, values: try values(row), links: try links(row, itemName: itemName))
        }
    }

    // MARK: Queries

    private func sql(_ language: GameLanguage) -> String {
        func name(_ prefix: String) -> String { language.column(prefix) }
        switch self {
        case .combination: return """
            SELECT A.ItmA_ID, B.\(name("Itm_Name_")) AS ItmA_Name, A.ItmB_ID, C.\(name("Itm_Name_")) AS ItmB_Name, Succ, Qty
            FROM DB_ItmtoCbo AS A
            JOIN ID_Itm_Name AS B ON A.ItmA_ID = B.Itm_ID
            JOIN ID_Itm_Name AS C ON A.ItmB_ID = C.Itm_ID
            WHERE A.ItmC_ID = ? ORDER BY A.Cbo_ID
            """
        case .gathering: return """
            SELECT A.Loc_ID, B.\(name("Loc_Name_")) AS Loc_Name, C.\(name("Loc_Ara_")) AS Loc_Ara,
                   A.Loc_GetType_ID, E.\(name("Loc_GetType_")) AS Loc_GetType, D.\(name("Rank_")) AS Rank
            FROM DB_ItmtoLoc AS A
            JOIN ID_Loc_Name AS B ON A.Loc_ID = B.Loc_ID
            JOIN ID_Loc_Ara AS C ON A.Loc_Ara_ID = C.Loc_Ara_ID
            JOIN ID_Rank AS D ON A.Rank_ID = D.Rank_ID
            JOIN ID_Loc_GetType AS E ON A.Loc_GetType_ID = E.Loc_GetType_ID
            WHERE A.Itm_ID = ? ORDER BY A.ID
            """
        case .monster: return """
            SELECT A.Mon_ID, B.\(name("Mon_Name_")) AS Mon_Name, D.\(name("Rank_")) AS Rank,
                   C.\(name("Mon_GetItmType_")) AS Mon_GetItmType, Qty, Pct
            FROM DB_ItmtoMon AS A
            JOIN ID_Mon_Name AS B ON A.Mon_ID = B.Mon_ID
            JOIN ID_Mon_GetItmType AS C ON A.Mon_GetItmType_ID = C.Mon_GetItmType_ID
            JOIN ID_Rank AS D ON A.Rank_ID = D.Rank_ID
            WHERE A.Itm_ID = ? ORDER BY A.ID
            """
        case .quest: return """
            SELECT A.Qst_ID, C.\(name("Qst_Name_")) AS Qst_Name, D.\(name("Qst_Lv_")) AS Qst_Lv, Type, Qty, Pct
            FROM DB_ItmtoQst AS A
            JOIN DB_Qst AS B ON A.Qst_ID = B.Qst_ID
            JOIN ID_Qst_Name AS C ON A.Qst_ID = C.Qst_ID
            JOIN ID_Qst_Lv AS D ON B.Qst_Lv_ID = D.Qst_Lv_ID
            WHERE A.Itm_ID = ? ORDER BY A.ID
            """
        case .arenaQuest: return """
            SELECT A.Ara_ID, B.\(name("Ara_Name_")) AS Ara_Name, Qty, Pct
            FROM DB_Ara_Itm AS A
            JOIN ID_Ara_Name AS B ON A.Ara_ID = B.Ara_ID
            WHERE A.Itm_ID = ? ORDER BY A.ID
            """
        case .huntersForHire: return """
            SELECT A.Hfh_ID, C.\(name("Hfh_Name_")) AS Hfh_Name, D.\(name("Qst_Lv_")) AS Hfh_Lv, Type, Qty, Pct
            FROM DB_ItmtoHfh AS A
            JOIN DB_Hfh AS B ON A.Hfh_ID = B.Hfh_ID
            JOIN ID_Hfh_Name AS C ON A.Hfh_ID = C.Hfh_ID
            JOIN ID_Qst_Lv AS D ON B.Lv_ID = D.Qst_Lv_ID
            WHERE A.Itm_ID = ? ORDER BY A.ID
            """
        case .meownsterHunters: return """
            SELECT A.PeliTeam_ID, C.\(name("PeliTeam_Zone_")) AS Zone, Icon, B.\(name("Rank_")) AS Rank, Qty, Pct
            FROM DB_ItmtoPeliTeam AS A
            JOIN ID_Rank AS B ON A.Rank_ID = B.Rank_ID
            JOIN ID_PeliTeam_Zone AS C ON A.Zone_ID = C.PeliTeam_Zone_ID
            WHERE A.Itm_ID = ? ORDER BY A.PeliTeam_ID
            """
        case .veggieElderGet, .veggieElderTrade:
            // Get: the elder gives this item for another (`ItmOut`). Trade: he takes it (`ItmIn`).
            let (match, other) = self == .veggieElderGet ? ("ItmOut_ID", "ItmIn_ID") : ("ItmIn_ID", "ItmOut_ID")
            return """
                SELECT A.\(other) AS Itm_ID, B.\(name("Itm_Name_")) AS Itm_Name, A.Loc_ID, C.\(name("Loc_Name_")) AS Loc_Name, Pct
                FROM DB_ItmtoVet AS A
                JOIN ID_Itm_Name AS B ON A.\(other) = B.Itm_ID
                JOIN ID_Loc_Name AS C ON A.Loc_ID = C.Loc_ID
                WHERE A.\(match) = ? ORDER BY A.Vet_ID
                """
        case .usedInCombination: return """
            SELECT A.ItmC_ID, B.\(name("Itm_Name_")) AS ItmC_Name, A.ItmB_ID, C.\(name("Itm_Name_")) AS ItmB_Name, Succ
            FROM DB_ItmtoCboU AS A
            JOIN ID_Itm_Name AS B ON A.ItmC_ID = B.Itm_ID
            JOIN ID_Itm_Name AS C ON A.ItmB_ID = C.Itm_ID
            WHERE A.ItmA_ID = ? ORDER BY A.Cbo_ID
            """
        case .weapon: return """
            SELECT A.Wpn_ID, B.Wpn_Type_ID, B.Rare, C.\(name("Wpn_Name_")) AS Wpn_Name, Type, Qty
            FROM DB_ItmtoWpn AS A
            JOIN DB_Wpn AS B ON A.Wpn_ID = B.Wpn_ID
            JOIN ID_Wpn_Name AS C ON A.Wpn_ID = C.Wpn_ID
            WHERE A.Itm_ID = ? ORDER BY A.ID
            """
        case .armor, .palicoWeapon, .palicoArmor:
            let (table, key) = switch self {
            case .armor: ("Amr", "Amr_ID")
            case .palicoWeapon: ("PeliWpn", "PeliWpn_ID")
            default: ("PeliAmr", "PeliAmr_ID")
            }
            return """
                SELECT A.\(key) AS Equipment_ID, B.Part, B.Rare, C.\(name("\(table)_Name_")) AS Name, Qty
                FROM DB_Itmto\(table) AS A
                JOIN DB_\(table) AS B ON A.\(key) = B.\(key)
                JOIN ID_\(table)_Name AS C ON A.\(key) = C.\(key)
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """
        case .decoration: return """
            SELECT A.Jew_ID, B.Itm_ID, C.\(name("Itm_Name_")) AS Jew_Name, Qty, \(Decoration.recipeColumns("B"))
            FROM DB_ItmtoJew AS A
            JOIN DB_Jew AS B ON A.Jew_ID = B.Jew_ID
            JOIN ID_Itm_Name AS C ON B.Itm_ID = C.Itm_ID
            WHERE A.Itm_ID = ? ORDER BY A.ID
            """
        case .kinsect: return """
            SELECT A.ISKinsect_ID, B.\(name("ISKinsect_Name_")) AS Name, C.Type, C.Rare, Qty
            FROM DB_ItmtoISKinsect AS A
            JOIN ID_ISKinsect_Name AS B ON A.ISKinsect_ID = B.ISKinsect_ID
            JOIN DB_ISKinsect AS C ON A.ISKinsect_ID = C.ISKinsect_ID
            WHERE A.Itm_ID = ? ORDER BY A.ID
            """
        }
    }

    // MARK: Rows

    /// The row's values, one per column in `columns`.
    private func values(_ row: Row) throws(DatabaseError) -> [DetailValue] {
        switch self {
        case .combination: [
            .icon(Self.itemIcon(try row.int("ItmA_ID")), try row.string("ItmA_Name")),
            .icon(Self.itemIcon(try row.int("ItmB_ID")), try row.string("ItmB_Name")),
            .text(try row.string("Succ")),
            // `Qty` is text such as "2 ~ 4" (Appendix A, Review bug 1).
            .text(try row.string("Qty")),
        ]
        case .gathering: [
            .text(try row.string("Loc_Name")),
            .text(try row.string("Loc_Ara")),
            .icon("Itm_GetType_\(try row.int("Loc_GetType_ID"))", try row.string("Loc_GetType")),
            .text(try row.string("Rank")),
        ]
        case .monster: [
            .icon(String(format: "Mon_S_%03d", try row.int("Mon_ID")), try row.string("Mon_Name")),
            .text(try row.string("Rank")),
            .text(try row.string("Mon_GetItmType")),
            .number(try row.int("Qty")),
            .percent(try row.double("Pct")),
        ]
        case .quest: [
            .text(try row.string("Qst_Name")),
            .text(try row.string("Qst_Lv")),
            .text(Self.questReward(try row.string("Type"))),
            .number(try row.int("Qty")),
            .percent(try row.double("Pct")),
        ]
        case .arenaQuest: [
            .text(try row.string("Ara_Name")),
            .number(try row.int("Qty")),
            .percent(try row.double("Pct")),
        ]
        case .huntersForHire: [
            .text(try row.string("Hfh_Name")),
            .text(try row.string("Hfh_Lv")),
            .text(Self.huntersForHireReward(try row.string("Type"))),
            .number(try row.int("Qty")),
            .percent(try row.double("Pct")),
        ]
        case .meownsterHunters: [
            Self.zone(try row.string("Zone"), icon: try row.int("Icon")),
            .text(try row.string("Rank")),
            .number(try row.int("Qty")),
            .percent(try row.double("Pct")),
        ]
        // The elder gives some items for nothing (`ItmIn_ID` −1, "---").
        case .veggieElderGet, .veggieElderTrade: [
            try row.int("Itm_ID") > 0 ? .icon(Self.itemIcon(try row.int("Itm_ID")), try row.string("Itm_Name")) : .text("–"),
            .text(Self.blankingPlaceholder(try row.string("Loc_Name"))),
            .percent(try row.double("Pct")),
        ]
        case .usedInCombination: [
            .icon(Self.itemIcon(try row.int("ItmC_ID")), try row.string("ItmC_Name")),
            .icon(Self.itemIcon(try row.int("ItmB_ID")), try row.string("ItmB_Name")),
            .text(try row.string("Succ")),
        ]
        case .weapon: [
            .icon(Self.equipmentIcon("Wpn", try row.int("Wpn_Type_ID"), try row.int("Rare")), try row.string("Wpn_Name")),
            .text(Self.weaponRecipe(try row.string("Type"))),
            .number(try row.int("Qty")),
        ]
        case .armor, .palicoArmor: [
            .icon(Self.equipmentIcon("Amr", try row.int("Part"), try row.int("Rare")), try row.string("Name")),
            .number(try row.int("Qty")),
        ]
        case .palicoWeapon: [
            .icon(Self.equipmentIcon("Wpn", try row.int("Part"), try row.int("Rare")), try row.string("Name")),
            .number(try row.int("Qty")),
        ]
        case .decoration: [
            .icon(Self.itemIcon(try row.int("Itm_ID")), Decoration.displayName(try row.string("Jew_Name"), recipe: try Decoration.recipe(in: row))),
            .number(try row.int("Qty")),
        ]
        case .kinsect: [
            .icon(Self.equipmentIcon("Wpn", try row.int("Type"), try row.int("Rare")), try row.string("Name")),
            .number(try row.int("Qty")),
        ]
        }
    }

    /// Where the row's cells lead, by column index, in the linked module's own IDs.
    private func links(_ row: Row, itemName: String) throws(DatabaseError) -> [Int : Destination] {
        func item(_ column: String) throws(DatabaseError) -> Destination {
            Destination(module: .item, entryID: try row.int(column))
        }
        return switch self {
        case .combination: [0: try item("ItmA_ID"), 1: try item("ItmB_ID")]
        case .usedInCombination: [0: try item("ItmC_ID"), 1: try item("ItmB_ID")]
        case .veggieElderGet, .veggieElderTrade: try row.int("Itm_ID") > 0 ? [0: try item("Itm_ID")] : [:]
        case .meownsterHunters: [0: Destination(module: .meownsterHunters, entryID: try row.int("PeliTeam_ID"))]
        case .gathering: [0: Destination(module: .location, entryID: try row.int("Loc_ID"), itemFilter: itemName)]
        case .monster: [0: Destination(module: .monster, entryID: try row.int("Mon_ID"))]
        case .quest: [0: Destination(module: .quest, entryID: try row.int("Qst_ID"))]
        case .arenaQuest: [0: Destination(module: .arenaQuest, entryID: try row.int("Ara_ID"))]
        case .huntersForHire: [0: Destination(module: .huntersForHire, entryID: try row.int("Hfh_ID"))]
        case .weapon: [0: Destination(module: .weapon, entryID: try row.int("Wpn_ID"))]
        case .armor: [0: Destination(module: .armor, entryID: try row.int("Equipment_ID"))]
        case .palicoWeapon: [0: Destination(module: .palicoWeapon, entryID: try row.int("Equipment_ID"))]
        case .palicoArmor: [0: Destination(module: .palicoArmor, entryID: try row.int("Equipment_ID"))]
        case .decoration: [0: Destination(module: .decoration, entryID: try row.int("Jew_ID"))]
        case .kinsect: [0: Destination(module: .kinsect, entryID: try row.int("ISKinsect_ID"))]
        }
    }

    // MARK: Formatting

    static func itemIcon(_ id: Int) -> String {
        String(format: "Itm_%04d", id)
    }

    /// `Wpn_<type><rarity>` and `Amr_<part><rarity>`, as the exe builds them. Palico weapons
    /// use parts 21–22 and Palico armor 11–12.
    private static func equipmentIcon(_ prefix: String, _ kind: Int, _ rarity: Int) -> String {
        String(format: "%@_%02d%02d", prefix, kind, rarity)
    }

    /// The data uses `---` (ID −1) for "none" or "any".
    private static func blankingPlaceholder(_ text: String) -> String {
        text == "---" ? "–" : text
    }

    /// A Meownster Hunters zone. `Icon` is a monster (`Mon_S_nnn`) or a zone picture
    /// (`PeliTeam_9nn`); −1 and −2 have none.
    private static func zone(_ name: String, icon: Int) -> DetailValue {
        let text = blankingPlaceholder(name)
        return switch icon {
        case 900...: .icon("PeliTeam_\(icon)", text)
        case 1...: .icon(String(format: "Mon_S_%03d", icon), text)
        default: .text(text)
        }
    }

    /// `DB_ItmtoQst.Type`: A, B and D are the main reward's lines 1, 2 and 3; C is the sub quest's.
    private static func questReward(_ type: String) -> String {
        switch type {
        case "A": String(localized: "MainQuestRewardLine1", table: "Dex")
        case "B": String(localized: "MainQuestRewardLine2", table: "Dex")
        case "C": String(localized: "SubQuestReward", table: "Dex")
        case "D": String(localized: "MainQuestRewardLine3", table: "Dex")
        default: type
        }
    }

    /// `DB_ItmtoHfh.Type`: location, success and big success rewards (form `s`'s labels).
    private static func huntersForHireReward(_ type: String) -> String {
        switch type {
        case "A": String(localized: "LocationReward", table: "Dex")
        case "B": String(localized: "SuccessReward", table: "Dex")
        case "C": String(localized: "BigSuccessReward", table: "Dex")
        default: type
        }
    }

    /// `DB_ItmtoWpn.Type`: P is produce (forge) and U is upgrade.
    private static func weaponRecipe(_ type: String) -> String {
        switch type {
        case "P": String(localized: "Produce", table: "Dex")
        case "U": String(localized: "Upgrade", table: "Dex")
        default: type
        }
    }
}
