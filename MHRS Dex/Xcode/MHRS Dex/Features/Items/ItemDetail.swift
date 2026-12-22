//
//  ItemDetail.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation
import MHDexKit

/// The tables of an item's detail: how to obtain the item, then what it is used for.
enum ItemDetailSection: String, CaseIterable, Sendable {
    case combination
    case gathering
    case monster
    case quest
    case meowcenaries
    case usedInCombination
    case weapon
    case armor
    case decoration
    case rampageSkill
    case rampageDecoration
    case palicoWeapon
    case palicoArmor

    var title: String {
        switch self {
        case .combination: String(localized: "Combination")
        case .gathering: String(localized: "Gathering")
        case .monster: String(localized: "Monster Drops")
        case .quest: String(localized: "Quest Rewards")
        case .meowcenaries: String(localized: "Meowcenaries Rewards")
        case .usedInCombination: String(localized: "Used in Combinations")
        case .weapon: String(localized: "Used for Weapons")
        case .armor: String(localized: "Used for Armor")
        case .decoration: String(localized: "Used for Decorations")
        case .rampageSkill: String(localized: "Used for Rampage Skills")
        case .rampageDecoration: String(localized: "Used for Rampage Decorations")
        case .palicoWeapon: String(localized: "Used for Buddy Weapons")
        case .palicoArmor: String(localized: "Used for Buddy Armor")
        }
    }

    var autosaveName: String {
        "ItemDetail.\(rawValue)"
    }

    var spec: DetailSectionSpec {
        DetailSectionSpec(id: rawValue, title: title, columns: columns, autosaveName: autosaveName)
    }

    var columns: [DetailColumn] {
        let quantity = DetailColumn.number("Qty", title: String(localized: "Quantity", table: "Dex"))
        let probability = DetailColumn.number("Prob", title: String(localized: "Probability", table: "Dex"), width: 54)
        let rank = DetailColumn.text("Rank", title: String(localized: "Rank"), width: 64)
        let level = DetailColumn.text("Level", title: String(localized: "Level", table: "Dex"), width: 96)
        return switch self {
        case .combination: [
            .name("ItemA", title: String(localized: "ItemA", table: "Dex"), width: 160),
            .text("ItemB", title: String(localized: "ItemB", table: "Dex"), width: 140),
            .number("Succ", title: String(localized: "SuccessPercent", table: "Dex"), width: 50),
            .number("Qty", title: String(localized: "Quantity", table: "Dex"), width: 44),
        ]
        case .gathering: [
            .name("Location", title: String(localized: "Location", table: "Dex"), width: 180),
            rank,
        ]
        case .monster: [
            .name("Monster", title: String(localized: "Monster", table: "Dex"), width: 160),
            rank,
            .text("Method", title: String(localized: "Method"), width: 130),
            quantity,
            probability,
        ]
        case .quest: [
            .name("Quest", title: String(localized: "Quest", table: "Dex")),
            level,
            quantity,
            probability,
        ]
        case .meowcenaries: [
            .name("Location", title: String(localized: "Location", table: "Dex"), width: 180),
            rank,
            quantity,
            probability,
        ]
        case .usedInCombination: [
            .name("Result", title: String(localized: "Result", table: "Dex"), width: 160),
            .text("ItemB", title: String(localized: "ItemB", table: "Dex"), width: 140),
            .number("Succ", title: String(localized: "SuccessPercent", table: "Dex"), width: 50),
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
        case .rampageSkill: [
            .name("RampageSkill", title: String(localized: "MHRRampageSkill", table: "Dex")),
            quantity,
        ]
        case .rampageDecoration: [
            .name("RampageDecoration", title: String(localized: "MHRRampageDecoration", table: "Dex")),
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
        }
    }

    static func loadDetail(
        for itemID: Int,
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> EntryDetail? {
        guard let item = try await ItemQuery.find(itemID, in: database, language: language) else {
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

        var stats: [(label: String, value: String)] = []
        if let category = item.category {
            stats.append((String(localized: "TypeLabel", table: "Dex"), category.title))
        }
        stats.append((String(localized: "Carry"), NumberText.dashForZero(item.carryLimit)))
        stats.append((String(localized: "SellPx", table: "Dex"), NumberText.dashForZero(item.sellPrice)))
        stats.append((String(localized: "BuyPx", table: "Dex"), NumberText.dashForZero(item.buyPrice)))

        return EntryDetail(
            iconName: item.iconName,
            title: item.name,
            badges: [BadgeView.rarity(item.rarity)],
            stats: stats,
            rows: rowsBySection
        )
    }

    func rows(
        itemID: Int,
        itemName: String,
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [DetailRow] {
        let rows = try await database.rows(sql(language), [SQLValue(itemID)])
        return try rows.enumerated().map { index, row throws(DatabaseError) in
            DetailRow(index: index, values: try values(row), links: try links(row, itemName: itemName))
        }
    }

    // MARK: - Queries

    private func sql(_ language: GameLanguage) -> String {
        func col(_ prefix: String) -> String { language.column(prefix) }
        switch self {
        case .combination:
            return """
            SELECT A.ItmA_ID, IA.Icon AS ItmA_Icon, IA.Color AS ItmA_Color, B.\(col("Itm_Name_")) AS ItmA_Name,
                   A.ItmB_ID, IB.Icon AS ItmB_Icon, IB.Color AS ItmB_Color, C.\(col("Itm_Name_")) AS ItmB_Name,
                   A.Succ, A.Qty
            FROM DB_ItmtoCbo AS A
            JOIN DB_Itm AS IA ON A.ItmA_ID = IA.Itm_ID
            JOIN ID_Itm_Name AS B ON A.ItmA_ID = B.Itm_ID
            LEFT JOIN DB_Itm AS IB ON A.ItmB_ID = IB.Itm_ID
            JOIN ID_Itm_Name AS C ON A.ItmB_ID = C.Itm_ID
            WHERE A.ItmC_ID = ? ORDER BY A.Cbo_ID
            """
        case .gathering:
            return """
            SELECT A.Loc_ID, B.\(col("Loc_Name_")) AS Loc_Name, C.\(col("Rank_")) AS Rank
            FROM DB_ItmtoLoc AS A
            JOIN ID_Loc_Name AS B ON A.Loc_ID = B.Loc_ID
            JOIN ID_Rank AS C ON A.Rank_ID = C.Rank_ID
            WHERE A.Itm_ID = ? ORDER BY A.ID
            """
        case .monster:
            return """
            SELECT A.Mon_ID, B.\(col("Mon_Name_")) AS Mon_Name, D.\(col("Rank_")) AS Rank,
                   C.\(col("Mon_GetItmType_")) AS Mon_GetItmType, A.Qty, A.Pct
            FROM DB_ItmtoMon AS A
            JOIN ID_Mon_Name AS B ON A.Mon_ID = B.Mon_ID
            JOIN ID_Mon_GetItmType AS C ON A.Mon_GetItmType_ID = C.Mon_GetItmType_ID
            JOIN ID_Rank AS D ON A.Rank_ID = D.Rank_ID
            WHERE A.Itm_ID = ? ORDER BY A.ID
            """
        case .quest:
            return """
            SELECT A.Qst_ID, C.\(col("Qst_Name_")) AS Qst_Name, D.\(col("Qst_Lv_")) AS Qst_Lv, A.Qty, A.Pct
            FROM DB_ItmtoQst AS A
            JOIN DB_Qst AS B ON A.Qst_ID = B.Qst_ID
            JOIN ID_Qst_Name AS C ON A.Qst_ID = C.Qst_ID
            JOIN ID_Qst_Lv AS D ON B.Qst_Lv_ID = D.Qst_Lv_ID
            WHERE A.Itm_ID = ? ORDER BY A.ID
            """
        case .meowcenaries:
            return """
            SELECT A.PaliTeam_ID, A.Loc_ID, B.\(col("Loc_Name_")) AS Loc_Name, A.Icon,
                   C.\(col("Rank_")) AS Rank, A.Qty, A.Pct
            FROM DB_ItmtoPaliTeam AS A
            JOIN ID_Loc_Name AS B ON A.Loc_ID = B.Loc_ID
            JOIN ID_Rank AS C ON A.Rank_ID = C.Rank_ID
            WHERE A.Itm_ID = ? ORDER BY A.PaliTeam_ID
            """
        case .usedInCombination:
            return """
            SELECT A.ItmC_ID, IC.Icon AS ItmC_Icon, IC.Color AS ItmC_Color, B.\(col("Itm_Name_")) AS ItmC_Name,
                   A.ItmB_ID, IB.Icon AS ItmB_Icon, IB.Color AS ItmB_Color, C.\(col("Itm_Name_")) AS ItmB_Name,
                   A.Succ
            FROM DB_ItmtoCboU AS A
            JOIN DB_Itm AS IC ON A.ItmC_ID = IC.Itm_ID
            JOIN ID_Itm_Name AS B ON A.ItmC_ID = B.Itm_ID
            LEFT JOIN DB_Itm AS IB ON A.ItmB_ID = IB.Itm_ID
            JOIN ID_Itm_Name AS C ON A.ItmB_ID = C.Itm_ID
            WHERE A.ItmA_ID = ? ORDER BY A.Cbo_ID
            """
        case .weapon:
            return """
            SELECT A.Wpn_ID, B.Wpn_Type_ID, B.Rare, C.\(col("Wpn_Name_")) AS Wpn_Name, A.Type, A.Qty
            FROM DB_ItmtoWpn AS A
            JOIN DB_Wpn AS B ON A.Wpn_ID = B.Wpn_ID
            JOIN ID_Wpn_Name AS C ON A.Wpn_ID = C.Wpn_ID
            WHERE A.Itm_ID = ? ORDER BY A.ID
            """
        case .armor, .palicoWeapon, .palicoArmor:
            let (table, key) = switch self {
            case .armor: ("Amr", "Amr_ID")
            case .palicoWeapon: ("PaliWpn", "PaliWpn_ID")
            default: ("PaliAmr", "PaliAmr_ID")
            }
            return """
            SELECT A.\(key) AS Equipment_ID, B.Part, B.Rare, C.\(col("\(table)_Name_")) AS Name, A.Qty
            FROM DB_Itmto\(table) AS A
            JOIN DB_\(table) AS B ON A.\(key) = B.\(key)
            JOIN ID_\(table)_Name AS C ON A.\(key) = C.\(key)
            WHERE A.Itm_ID = ? ORDER BY A.ID
            """
        case .decoration:
            return """
            SELECT A.Dco_ID, B.Icon, B.Color, C.\(col("Dco_Name_")) AS Dco_Name, A.Qty
            FROM DB_ItmtoDco AS A
            JOIN DB_Dco AS B ON A.Dco_ID = B.Dco_ID
            JOIN ID_Dco_Name AS C ON A.Dco_ID = C.Dco_ID
            WHERE A.Itm_ID = ? ORDER BY A.ID
            """
        case .rampageSkill:
            return """
            SELECT A.RampSkl_ID, B.Color, C.\(col("RampSkl_Name_")) AS RampSkl_Name, A.Qty
            FROM DB_ItmtoRampSkl AS A
            JOIN DB_RampSkl AS B ON A.RampSkl_ID = B.RampSkl_ID
            JOIN ID_RampSkl_Name AS C ON A.RampSkl_ID = C.RampSkl_ID
            WHERE A.Itm_ID = ? ORDER BY A.ID
            """
        case .rampageDecoration:
            return """
            SELECT A.RampDco_ID, B.Slot, B.Color, C.\(col("RampDco_Name_")) AS RampDco_Name, A.Qty
            FROM DB_ItmtoRampDco AS A
            JOIN DB_RampDco AS B ON A.RampDco_ID = B.RampDco_ID
            JOIN ID_RampDco_Name AS C ON A.RampDco_ID = C.RampDco_ID
            WHERE A.Itm_ID = ? ORDER BY A.ID
            """
        }
    }

    // MARK: - Rows

    private func values(_ row: Row) throws(DatabaseError) -> [DetailValue] {
        switch self {
        case .combination:
            let itemB: DetailValue
            if try row.int("ItmB_ID") > 0 {
                let icon = ItemQuery.iconName(icon: try row.int("ItmB_Icon"), color: try row.int("ItmB_Color"))
                itemB = .icon(icon, try row.string("ItmB_Name"))
            } else {
                itemB = .text("–")
            }
            return [
                .icon(ItemQuery.iconName(icon: try row.int("ItmA_Icon"), color: try row.int("ItmA_Color")), try row.string("ItmA_Name")),
                itemB,
                .text(try row.string("Succ")),
                .number(try row.int("Qty")),
            ]
        case .gathering:
            return [
                .text(try row.string("Loc_Name")),
                .text(try row.string("Rank")),
            ]
        case .monster:
            return [
                .icon(String(format: "Mon_S_%03d", try row.int("Mon_ID")), try row.string("Mon_Name")),
                .text(try row.string("Rank")),
                .text(try row.string("Mon_GetItmType")),
                .number(try row.int("Qty")),
                .percent(try row.double("Pct")),
            ]
        case .quest:
            return [
                .text(try row.string("Qst_Name")),
                .text(try row.string("Qst_Lv")),
                .number(try row.int("Qty")),
                .percent(try row.double("Pct")),
            ]
        case .meowcenaries:
            return [
                .icon(String(format: "PaliTeam_%03d", try row.int("Icon")), try row.string("Loc_Name")),
                .text(try row.string("Rank")),
                .number(try row.int("Qty")),
                .percent(try row.double("Pct")),
            ]
        case .usedInCombination:
            let itemB: DetailValue
            if try row.int("ItmB_ID") > 0 {
                let icon = ItemQuery.iconName(icon: try row.int("ItmB_Icon"), color: try row.int("ItmB_Color"))
                itemB = .icon(icon, try row.string("ItmB_Name"))
            } else {
                itemB = .text("–")
            }
            return [
                .icon(ItemQuery.iconName(icon: try row.int("ItmC_Icon"), color: try row.int("ItmC_Color")), try row.string("ItmC_Name")),
                itemB,
                .text(try row.string("Succ")),
            ]
        case .weapon:
            return [
                .icon(Self.equipmentIcon("Wpn", try row.int("Wpn_Type_ID"), try row.int("Rare")), try row.string("Wpn_Name")),
                .text(Self.weaponRecipe(try row.string("Type"))),
                .number(try row.int("Qty")),
            ]
        case .armor, .palicoArmor:
            return [
                .icon(Self.equipmentIcon("Amr", try row.int("Part"), try row.int("Rare")), try row.string("Name")),
                .number(try row.int("Qty")),
            ]
        case .palicoWeapon:
            return [
                .icon(Self.equipmentIcon("Wpn", try row.int("Part"), try row.int("Rare")), try row.string("Name")),
                .number(try row.int("Qty")),
            ]
        case .decoration:
            return [
                .icon(ItemQuery.iconName(icon: try row.int("Icon"), color: try row.int("Color")), try row.string("Dco_Name")),
                .number(try row.int("Qty")),
            ]
        case .rampageSkill:
            return [
                .icon(String(format: "RampSkl_%02d", try row.int("Color")), try row.string("RampSkl_Name")),
                .number(try row.int("Qty")),
            ]
        case .rampageDecoration:
            return [
                .icon(String(format: "RampDco_%d_%02d", try row.int("Slot"), try row.int("Color")), try row.string("RampDco_Name")),
                .number(try row.int("Qty")),
            ]
        }
    }

    private func links(_ row: Row, itemName: String) throws(DatabaseError) -> [Int : Destination] {
        func item(_ column: String) throws(DatabaseError) -> Destination {
            Destination(module: .item, entryID: try row.int(column))
        }
        switch self {
        case .combination:
            var result: [Int : Destination] = [0: try item("ItmA_ID")]
            if try row.int("ItmB_ID") > 0 {
                result[1] = try item("ItmB_ID")
            }
            return result
        case .usedInCombination:
            var result: [Int : Destination] = [0: try item("ItmC_ID")]
            if try row.int("ItmB_ID") > 0 {
                result[1] = try item("ItmB_ID")
            }
            return result
        case .gathering:
            return [0: Destination(module: .location, entryID: try row.int("Loc_ID"), itemFilter: itemName)]
        case .monster:
            return [0: Destination(module: .monster, entryID: try row.int("Mon_ID"))]
        case .quest:
            return [0: Destination(module: .quest, entryID: try row.int("Qst_ID"))]
        case .meowcenaries:
            return [0: Destination(module: .meowcenaries, entryID: try row.int("PaliTeam_ID"))]
        case .weapon:
            return [0: Destination(module: .weapon, entryID: try row.int("Wpn_ID"))]
        case .armor:
            return [0: Destination(module: .armor, entryID: try row.int("Equipment_ID"))]
        case .decoration:
            return [0: Destination(module: .decoration, entryID: try row.int("Dco_ID"))]
        case .rampageSkill:
            return [0: Destination(module: .rampageSkill, entryID: try row.int("RampSkl_ID"))]
        case .rampageDecoration:
            return [0: Destination(module: .rampageDecoration, entryID: try row.int("RampDco_ID"))]
        case .palicoWeapon:
            return [0: Destination(module: .palicoWeapon, entryID: try row.int("Equipment_ID"))]
        case .palicoArmor:
            return [0: Destination(module: .palicoArmor, entryID: try row.int("Equipment_ID"))]
        }
    }

    private static func equipmentIcon(_ prefix: String, _ kind: Int, _ rarity: Int) -> String {
        String(format: "%@_%02d%02d", prefix, kind, rarity)
    }

    private static func weaponRecipe(_ type: String) -> String {
        switch type {
        case "P": String(localized: "Produce", table: "Dex")
        case "U": String(localized: "Upgrade", table: "Dex")
        default: type
        }
    }
}
