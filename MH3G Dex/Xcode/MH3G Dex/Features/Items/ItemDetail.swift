//
//  ItemDetail.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation
import MHDexKit

/// The tables of an item's detail: how to get the item, then what it's used for.
enum ItemDetailSection: String, CaseIterable, Sendable {
    case combination
    case veggieElderGet
    case argosyGet
    case gathering
    case monster
    case quest
    case arenaQuest
    case huntersForHire
    case huntingFleet
    case usedInCombination
    case veggieElderTrade
    case argosyTrade
    case villagerRequest
    case weapon
    case armor
    case decoration

    var title: String {
        switch self {
        case .combination: String(localized: "Combination")
        case .veggieElderGet: String(localized: "Veggie Elder Trades for This")
        case .argosyGet: String(localized: "Argosy Captain (Receive)")
        case .gathering: String(localized: "Gathering")
        case .monster: String(localized: "Monster Drops")
        case .quest: String(localized: "Quest Rewards")
        case .arenaQuest: String(localized: "Arena Quest Rewards")
        case .huntersForHire: String(localized: "Hunters for Hire Rewards")
        case .huntingFleet: String(localized: "Hunting Fleet Rewards")
        case .usedInCombination: String(localized: "Used in Combinations")
        case .veggieElderTrade: String(localized: "Veggie Elder Trades This For")
        case .argosyTrade: String(localized: "Argosy Captain (Trade)")
        case .villagerRequest: String(localized: "Villager Requests")
        case .weapon: String(localized: "Used for Weapons")
        case .armor: String(localized: "Used for Armor")
        case .decoration: String(localized: "Used for Decorations")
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
        guard let item = try await ItemQueries.find(itemID, in: database, language: language) else {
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
            (String(localized: "Carry"), item.carryText),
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
        let level = DetailColumn.text("Level", title: String(localized: "Level", table: "Dex"), width: 64)
        let reward = DetailColumn.text("Reward", title: String(localized: "Reward", table: "Dex"), width: 120)
        let location = DetailColumn.text("Location", title: String(localized: "Location", table: "Dex"), width: 110)
        return switch self {
        case .combination: [
            .name("ItemA", title: String(localized: "ItemA", table: "Dex"), width: 160),
            .text("ItemB", title: String(localized: "ItemB", table: "Dex"), width: 140),
            .number("Succ", title: String(localized: "SuccessPercent", table: "Dex"), width: 50),
            .number("Qty", title: String(localized: "Quantity", table: "Dex"), width: 44),
        ]
        case .veggieElderGet: [
            .name("ItemOut", title: String(localized: "ItemOut", table: "Dex")),
            location,
            probability,
        ]
        case .argosyGet: [
            .name("Location", title: String(localized: "Location", table: "Dex"), width: 160),
            .text("Pt", title: String(localized: "Point", table: "Dex"), width: 60),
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
        case .huntingFleet: [
            .name("Destination", title: String(localized: "HuntingFleet", table: "Dex"), width: 180),
            .text("Type", title: String(localized: "TypeLabel", table: "Dex"), width: 50),
            quantity,
            probability,
        ]
        case .usedInCombination: [
            .name("Result", title: String(localized: "ItemC", table: "Dex"), width: 160),
            .text("ItemB", title: String(localized: "ItemB", table: "Dex"), width: 140),
            .number("Succ", title: String(localized: "SuccessPercent", table: "Dex"), width: 50),
        ]
        case .veggieElderTrade: [
            .name("ItemIn", title: String(localized: "ItemIn", table: "Dex")),
            location,
            probability,
        ]
        case .argosyTrade: [
            .name("Argosy", title: String(localized: "ArgosyCaptain", table: "Dex"), width: 160),
            .text("Pt", title: String(localized: "Point", table: "Dex"), width: 60),
        ]
        case .villagerRequest: [
            .name("Request", title: String(localized: "VillagerRequest", table: "Dex"), width: 200),
            quantity,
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
        }
    }

    /// The section's rows for item `itemID`.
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
        case .combination:
            return """
                SELECT A.ItmA_ID, B.\(name("Itm_Name_")) AS ItmA_Name, A.ItmB_ID, C.\(name("Itm_Name_")) AS ItmB_Name, Succ, Qty
                FROM DB_ItmtoCbo AS A
                JOIN ID_Itm_Name AS B ON A.ItmA_ID = B.Itm_ID
                JOIN ID_Itm_Name AS C ON A.ItmB_ID = C.Itm_ID
                WHERE A.ItmC_ID = ? ORDER BY A.Cbo_ID
                """
        case .veggieElderGet, .veggieElderTrade:
            let (match, other) = self == .veggieElderGet ? ("ItmIn_ID", "ItmOut_ID") : ("ItmOut_ID", "ItmIn_ID")
            return """
                SELECT A.\(other) AS Itm_ID, B.\(name("Itm_Name_")) AS Itm_Name,
                       A.Loc_ID, C.\(name("Loc_Name_")) AS Loc_Name, Pct
                FROM DB_ItmtoVet AS A
                JOIN ID_Itm_Name AS B ON A.\(other) = B.Itm_ID
                JOIN ID_Loc_Name AS C ON A.Loc_ID = C.Loc_ID
                WHERE A.\(match) = ? ORDER BY A.Vet_ID
                """
        case .argosyGet:
            return """
                SELECT A.Act_ID, A.Pt, B.\(name("Act_Loc_")) AS Act_Loc
                FROM DB_ItmtoAct AS A
                JOIN ID_Act_Loc AS B ON A.Act_Loc_ID = B.Act_Loc_ID
                WHERE A.Itm_ID = ? AND A.Type = 'I' ORDER BY A.Act_ID
                """
        case .gathering:
            return """
                SELECT A.Loc_ID, B.\(name("Loc_Name_")) AS Loc_Name, C.\(name("Loc_Ara_")) AS Loc_Ara,
                       E.\(name("Loc_GetType_")) AS Loc_GetType, D.\(name("Rank_")) AS Rank
                FROM DB_ItmtoLoc AS A
                JOIN ID_Loc_Name AS B ON A.Loc_ID = B.Loc_ID
                JOIN ID_Loc_Ara AS C ON A.Loc_Ara_ID = C.Loc_Ara_ID
                JOIN ID_Rank AS D ON A.Rank_ID = D.Rank_ID
                JOIN ID_Loc_GetType AS E ON A.Loc_GetType_ID = E.Loc_GetType_ID
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """
        case .monster:
            return """
                SELECT A.Mon_ID, B.\(name("Mon_Name_")) AS Mon_Name, D.\(name("Rank_")) AS Rank,
                       C.\(name("Mon_GetItmType_")) AS Mon_GetItmType, Qty, Pct
                FROM DB_ItmtoMon AS A
                JOIN ID_Mon_Name AS B ON A.Mon_ID = B.Mon_ID
                JOIN ID_Mon_GetItmType AS C ON A.Mon_GetItmType_ID = C.Mon_GetItmType_ID
                JOIN ID_Rank AS D ON A.Rank_ID = D.Rank_ID
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """
        case .quest:
            return """
                SELECT A.Qst_ID, C.\(name("Qst_Name_")) AS Qst_Name, D.\(name("Qst_Lv_")) AS Qst_Lv, Type, Qty, Pct
                FROM DB_ItmtoQst AS A
                JOIN DB_Qst AS B ON A.Qst_ID = B.Qst_ID
                JOIN ID_Qst_Name AS C ON A.Qst_ID = C.Qst_ID
                JOIN ID_Qst_Lv AS D ON B.Qst_Lv_ID = D.Qst_Lv_ID
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """
        case .arenaQuest:
            return """
                SELECT A.Ara_ID, B.\(name("Ara_Name_")) AS Ara_Name, Qty, Pct
                FROM DB_ItmtoAra AS A
                JOIN ID_Ara_Name AS B ON A.Ara_ID = B.Ara_ID
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """
        case .huntersForHire:
            return """
                SELECT A.Hfh_ID, C.\(name("Hfh_Name_")) AS Hfh_Name, D.\(name("Qst_Lv_")) AS Hfh_Lv, Type, Qty, Pct
                FROM DB_ItmtoHfh AS A
                JOIN DB_Hfh AS B ON A.Hfh_ID = B.Hfh_ID
                JOIN ID_Hfh_Name AS C ON A.Hfh_ID = C.Hfh_ID
                JOIN ID_Qst_Lv AS D ON B.Lv_ID = D.Qst_Lv_ID
                WHERE CAST(A.Itm_ID AS INTEGER) = ? ORDER BY A.ID
                """
        case .huntingFleet:
            return """
                SELECT A.Flt_ID, B.\(name("Flt_Name_")) AS Flt_Name, A.Type, A.Qty, A.Pct
                FROM DB_ItmtoFlt AS A
                JOIN ID_Flt_Name AS B ON A.Flt_ID = B.Flt_ID
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """
        case .usedInCombination:
            return """
                SELECT A.ItmC_ID, B.\(name("Itm_Name_")) AS ItmC_Name, A.ItmB_ID, C.\(name("Itm_Name_")) AS ItmB_Name, Succ
                FROM DB_ItmtoCboU AS A
                JOIN ID_Itm_Name AS B ON A.ItmC_ID = B.Itm_ID
                JOIN ID_Itm_Name AS C ON A.ItmB_ID = C.Itm_ID
                WHERE A.ItmA_ID = ? ORDER BY A.Cbo_ID
                """
        case .argosyTrade:
            return """
                SELECT A.Act_ID, A.Pt
                FROM DB_ItmtoAct AS A
                WHERE A.Itm_ID = ? AND A.Type = 'O' ORDER BY A.Act_ID
                """
        case .villagerRequest:
            return """
                SELECT A.VlgRqst_ID, B.\(name("VlgRqst_Name_")) AS VlgRqst_Name, A.Qty
                FROM DB_ItmtoVlgRqst AS A
                JOIN ID_VlgRqst_Name AS B ON A.VlgRqst_ID = B.VlgRqst_ID
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """
        case .weapon:
            return """
                SELECT A.Wpn_ID, B.Wpn_Type_ID, B.Rare, C.\(name("Wpn_Name_")) AS Wpn_Name, Type, Qty
                FROM DB_ItmtoWpn AS A
                JOIN DB_Wpn AS B ON A.Wpn_ID = B.Wpn_ID
                JOIN ID_Wpn_Name AS C ON A.Wpn_ID = C.Wpn_ID
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """
        case .armor:
            return """
                SELECT A.Amr_ID, B.Part, B.Rare, C.\(name("Amr_Name_")) AS Amr_Name, Qty
                FROM DB_ItmtoAmr AS A
                JOIN DB_Amr AS B ON A.Amr_ID = B.Amr_ID
                JOIN ID_Amr_Name AS C ON A.Amr_ID = C.Amr_ID
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """
        case .decoration:
            return """
                SELECT A.Jew_ID, B.Itm_ID, C.\(name("Itm_Name_")) AS Jew_Name, Qty, \(DecorationQueries.recipeColumns("B"))
                FROM DB_ItmtoJew AS A
                JOIN DB_Jew AS B ON A.Jew_ID = B.Jew_ID
                JOIN ID_Itm_Name AS C ON B.Itm_ID = C.Itm_ID
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """
        }
    }

    // MARK: Rows

    /// The row's values, one per column in `columns`.
    private func values(_ row: Row) throws(DatabaseError) -> [DetailValue] {
        switch self {
        case .combination:
            [
                .icon(Self.itemIcon(try row.int("ItmA_ID")), try row.string("ItmA_Name")),
                .icon(Self.itemIcon(try row.int("ItmB_ID")), try row.string("ItmB_Name")),
                .text(try row.string("Succ")),
                .text(try row.string("Qty")),
            ]
        case .veggieElderGet, .veggieElderTrade:
            [
                try Self.optionalItem(id: row.int("Itm_ID"), name: row.string("Itm_Name")),
                .text(Self.blankingPlaceholder(try row.string("Loc_Name"))),
                .percent(try row.double("Pct")),
            ]
        case .argosyGet:
            [
                .text(Self.blankingPlaceholder(try row.string("Act_Loc"))),
                .text(try row.string("Pt")),
            ]
        case .gathering:
            [
                .text(try row.string("Loc_Name")),
                .text(try row.string("Loc_Ara")),
                .text(try row.string("Loc_GetType")),
                .text(try row.string("Rank")),
            ]
        case .monster:
            [
                .icon(String(format: "Mon_S_%02d", try row.int("Mon_ID")), try row.string("Mon_Name")),
                .text(try row.string("Rank")),
                .text(try row.string("Mon_GetItmType")),
                .number(try row.int("Qty")),
                .percent(try row.double("Pct")),
            ]
        case .quest:
            [
                .text(try row.string("Qst_Name")),
                .text(try row.string("Qst_Lv")),
                .text(Self.questReward(try row.string("Type"))),
                .number(try row.int("Qty")),
                .percent(try row.double("Pct")),
            ]
        case .arenaQuest:
            [
                .text(try row.string("Ara_Name")),
                .number(try row.int("Qty")),
                .percent(try row.double("Pct")),
            ]
        case .huntersForHire:
            [
                .text(try row.string("Hfh_Name")),
                .text(try row.string("Hfh_Lv")),
                .text(Self.huntersForHireReward(try row.string("Type"))),
                .number(try row.int("Qty")),
                .percent(try row.double("Pct")),
            ]
        case .huntingFleet:
            [
                .text(try row.string("Flt_Name")),
                .text(try row.string("Type")),
                .number(try row.int("Qty")),
                .percent(try row.double("Pct")),
            ]
        case .usedInCombination:
            [
                .icon(Self.itemIcon(try row.int("ItmC_ID")), try row.string("ItmC_Name")),
                .icon(Self.itemIcon(try row.int("ItmB_ID")), try row.string("ItmB_Name")),
                .text(try row.string("Succ")),
            ]
        case .argosyTrade:
            [
                .text(String(localized: "ArgosyCaptain", table: "Dex")),
                .text(try row.string("Pt")),
            ]
        case .villagerRequest:
            [
                .text(try row.string("VlgRqst_Name")),
                .number(try row.int("Qty")),
            ]
        case .weapon:
            [
                .icon(Self.equipmentIcon("Wpn", try row.int("Wpn_Type_ID"), try row.int("Rare")), try row.string("Wpn_Name")),
                .text(Self.weaponRecipe(try row.string("Type"))),
                .number(try row.int("Qty")),
            ]
        case .armor:
            [
                .icon(Self.equipmentIcon("Amr", try row.int("Part"), try row.int("Rare")), try row.string("Amr_Name")),
                .number(try row.int("Qty")),
            ]
        case .decoration:
            [
                .icon(
                    Self.itemIcon(try row.int("Itm_ID")),
                    DecorationQueries.displayName(try row.string("Jew_Name"), recipe: try DecorationQueries.recipe(in: row))
                ),
                .number(try row.int("Qty")),
            ]
        }
    }

    /// Where the row's cells lead, by column index, in the linked module's own IDs.
    private func links(_ row: Row, itemName: String) throws(DatabaseError) -> [Int : Destination] {
        func item(_ column: String) throws(DatabaseError) -> Destination {
            Destination(module: .item, entryID: try row.int(column))
        }
        switch self {
        case .combination:
            return [0 : try item("ItmA_ID"), 1 : try item("ItmB_ID")]
        case .veggieElderGet, .veggieElderTrade:
            var result: [Int : Destination] = [:]
            if try row.int("Itm_ID") > 0 {
                result[0] = try item("Itm_ID")
            }
            let locationID = try row.int("Loc_ID")
            if locationID > 0 {
                result[1] = Destination(module: .location, entryID: locationID)
            }
            return result
        case .argosyGet, .argosyTrade:
            return [0 : Destination(module: .argosyCaptain, entryID: try row.int("Act_ID"))]
        case .gathering:
            return [0 : Destination(module: .location, entryID: try row.int("Loc_ID"), itemFilter: itemName)]
        case .monster:
            return [0 : Destination(module: .monster, entryID: try row.int("Mon_ID"))]
        case .quest:
            return [0 : Destination(module: .quest, entryID: try row.int("Qst_ID"))]
        case .arenaQuest:
            return [0 : Destination(module: .arenaQuest, entryID: try row.int("Ara_ID"))]
        case .huntersForHire:
            return [0 : Destination(module: .huntersForHire, entryID: try row.int("Hfh_ID"))]
        case .huntingFleet:
            return [0 : Destination(module: .huntingFleet, entryID: try row.int("Flt_ID"))]
        case .usedInCombination:
            return [0 : try item("ItmC_ID"), 1 : try item("ItmB_ID")]
        case .villagerRequest:
            return [0 : Destination(module: .villagerRequest, entryID: try row.int("VlgRqst_ID"))]
        case .weapon:
            return [0 : Destination(module: .weapon, entryID: try row.int("Wpn_ID"))]
        case .armor:
            return [0 : Destination(module: .armor, entryID: try row.int("Amr_ID"))]
        case .decoration:
            return [0 : Destination(module: .decoration, entryID: try row.int("Jew_ID"))]
        }
    }

    // MARK: Formatting

    static func itemIcon(_ id: Int) -> String {
        String(format: "Itm_%04d", id)
    }

    private static func optionalItem(id: Int, name: String) -> DetailValue {
        id > 0 ? .icon(itemIcon(id), name) : .text("–")
    }

    private static func equipmentIcon(_ prefix: String, _ kind: Int, _ rarity: Int) -> String {
        String(format: "%@_%02d%02d", prefix, kind, rarity)
    }

    private static func blankingPlaceholder(_ text: String) -> String {
        text == "---" ? "–" : text
    }

    /// `DB_ItmtoQst.Type`: A and B are main reward lines 1–2.
    private static func questReward(_ type: String) -> String {
        switch type {
        case "A": String(localized: "MainQuestRewardLine1", table: "Dex")
        case "B": String(localized: "MainQuestRewardLine2", table: "Dex")
        default: type
        }
    }

    /// `DB_ItmtoHfh.Type`: A = Base Reward, B = Success Reward, C = Big Success Reward.
    private static func huntersForHireReward(_ type: String) -> String {
        switch type {
        case "A": String(localized: "BaseReward", table: "Dex")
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
