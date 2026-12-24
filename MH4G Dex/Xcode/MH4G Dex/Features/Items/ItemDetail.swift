//
//  ItemDetail.swift
//  MH4G Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation
import MHDexKit

/// The tables of an item's detail: how to get the item, then what it's used for.
enum ItemDetailSection: String, CaseIterable, Sendable {
    case combination
    case wyporiumGet
    case veggieElderGet
    case gathering
    case monster
    case quest
    case guildQuest
    case arenaQuest
    case huntersForHire
    case meownsterHunters
    case usedInCombination
    case wyporiumTrade
    case veggieElderTrade
    case weapon
    case armor
    case decoration
    case palicoWeapon
    case palicoArmor

    var title: String {
        switch self {
        case .combination: String(localized: "Combination")
        case .wyporiumGet: String(localized: "Wyporium Trade (Receive)")
        case .veggieElderGet: String(localized: "Veggie Elder Trades for This")
        case .gathering: String(localized: "Gathering")
        case .monster: String(localized: "Monster Drops")
        case .quest: String(localized: "Quest Rewards")
        case .guildQuest: String(localized: "Guild Quest Rewards")
        case .arenaQuest: String(localized: "Arena Quest Rewards")
        case .huntersForHire: String(localized: "Hunters for Hire Rewards")
        case .meownsterHunters: String(localized: "Meownster Hunters Rewards")
        case .usedInCombination: String(localized: "Used in Combinations")
        case .wyporiumTrade: String(localized: "Wyporium Trade (Give)")
        case .veggieElderTrade: String(localized: "Veggie Elder Trades This For")
        case .weapon: String(localized: "Used for Weapons")
        case .armor: String(localized: "Used for Armor")
        case .decoration: String(localized: "Used for Decorations")
        case .palicoWeapon: String(localized: "Used for Palico Weapons")
        case .palicoArmor: String(localized: "Used for Palico Armor")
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
        case .wyporiumGet: [
            .name("ItemOut1", title: String(localized: "ItemOut", table: "Dex"), width: 160),
            .text("ItemOut2", title: String(localized: "ItemB", table: "Dex"), width: 130),
            .text("Quest", title: String(localized: "Quest", table: "Dex"), width: 160),
        ]
        case .veggieElderGet: [
            .name("ItemIn", title: String(localized: "ItemIn", table: "Dex")),
            location,
            quantity,
            probability,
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
        case .guildQuest: [
            .name("Monster", title: String(localized: "Monster", table: "Dex"), width: 150),
            .text("Level", title: String(localized: "Level", table: "Dex"), width: 84),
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
            .name("Monster", title: String(localized: "Monster", table: "Dex"), width: 150),
            location,
            rank,
            .text("Distance", title: String(localized: "Distance", table: "Dex"), width: 80),
            quantity,
            probability,
        ]
        case .usedInCombination: [
            .name("Result", title: String(localized: "ItemC", table: "Dex"), width: 160),
            .text("ItemB", title: String(localized: "ItemB", table: "Dex"), width: 140),
            .number("Succ", title: String(localized: "SuccessPercent", table: "Dex"), width: 50),
        ]
        case .wyporiumTrade: [
            .name("ItemIn", title: String(localized: "ItemIn", table: "Dex"), width: 160),
            .text("ItemOut2", title: String(localized: "ItemB", table: "Dex"), width: 140),
        ]
        case .veggieElderTrade: [
            .name("ItemOut", title: String(localized: "ItemOut", table: "Dex")),
            location,
            quantity,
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
        case .wyporiumGet:
            return """
                SELECT A.ItmOut1_ID, B.\(name("Itm_Name_")) AS ItmOut1_Name,
                       A.ItmOut2_ID, C.\(name("Itm_Name_")) AS ItmOut2_Name,
                       A.Qst_ID, D.\(name("Qst_Name_")) AS Qst_Name
                FROM DB_ItmtoWwt AS A
                JOIN ID_Itm_Name AS B ON A.ItmOut1_ID = B.Itm_ID
                JOIN ID_Itm_Name AS C ON A.ItmOut2_ID = C.Itm_ID
                JOIN ID_Qst_Name AS D ON A.Qst_ID = D.Qst_ID
                WHERE A.ItmIn_ID = ? ORDER BY A.Wwt_ID
                """
        case .veggieElderGet, .veggieElderTrade:
            let (match, other) = self == .veggieElderGet ? ("ItmOut_ID", "ItmIn_ID") : ("ItmIn_ID", "ItmOut_ID")
            return """
                SELECT A.\(other) AS Itm_ID, B.\(name("Itm_Name_")) AS Itm_Name,
                       A.Loc_ID, C.\(name("Loc_Name_")) AS Loc_Name, Qty, Pct
                FROM DB_ItmtoVet AS A
                JOIN ID_Itm_Name AS B ON A.\(other) = B.Itm_ID
                JOIN ID_Loc_Name AS C ON A.Loc_ID = C.Loc_ID
                WHERE A.\(match) = ? ORDER BY A.Vet_ID
                """
        case .gathering:
            return """
                SELECT A.Loc_ID, B.\(name("Loc_Name_")) AS Loc_Name, C.\(name("Loc_Ara_")) AS Loc_Ara,
                       A.Loc_GetType_ID, E.\(name("Loc_GetType_")) AS Loc_GetType, D.\(name("Rank_")) AS Rank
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
        case .guildQuest:
            return """
                SELECT A.Mon_ID, B.\(name("Mon_Name_")) AS Mon_Name, A.Rank, A.Type, A.Qty, A.Pct
                FROM DB_ItmtoGid AS A
                JOIN ID_Mon_Name AS B ON A.Mon_ID = B.Mon_ID
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """
        case .arenaQuest:
            return """
                SELECT A.Ara_ID, B.\(name("Ara_Name_")) AS Ara_Name, Qty, Pct
                FROM DB_Ara_Itm AS A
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
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """
        case .meownsterHunters:
            return """
                SELECT A.FelyTeam_ID, B.Mon_ID, M.\(name("Mon_Name_")) AS Mon_Name,
                       L.\(name("Loc_Name_")) AS Loc_Name, R.\(name("Rank_")) AS Rank,
                       D.\(name("FelyTeam_Dist_")) AS Dist, A.Qty, A.Pct
                FROM DB_ItmtoFelyTeam AS A
                JOIN DB_FelyTeam AS B ON A.FelyTeam_ID = B.FelyTeam_ID
                JOIN ID_Mon_Name AS M ON B.Mon_ID = M.Mon_ID
                JOIN ID_Loc_Name AS L ON B.Loc_ID = L.Loc_ID
                JOIN ID_Rank AS R ON B.Rank_ID = R.Rank_ID
                JOIN ID_FelyTeam_Dist AS D ON B.Dist_ID = D.FelyTeam_Dist_ID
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
        case .wyporiumTrade:
            return """
                SELECT A.ItmIn_ID, B.\(name("Itm_Name_")) AS ItmIn_Name,
                       A.ItmOut2_ID, C.\(name("Itm_Name_")) AS ItmOut2_Name
                FROM DB_ItmtoWwtU AS A
                JOIN ID_Itm_Name AS B ON A.ItmIn_ID = B.Itm_ID
                JOIN ID_Itm_Name AS C ON A.ItmOut2_ID = C.Itm_ID
                WHERE A.ItmOut1_ID = ? ORDER BY A.Wwt_ID
                """
        case .weapon:
            return """
                SELECT A.Wpn_ID, B.Wpn_Type_ID, B.Rare, C.\(name("Wpn_Name_")) AS Wpn_Name, Type, Qty
                FROM DB_ItmtoWpn AS A
                JOIN DB_Wpn AS B ON A.Wpn_ID = B.Wpn_ID
                JOIN ID_Wpn_Name AS C ON A.Wpn_ID = C.Wpn_ID
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """
        case .armor, .palicoWeapon, .palicoArmor:
            let (table, key) = switch self {
            case .armor: ("Amr", "Amr_ID")
            case .palicoWeapon: ("FelyWpn", "FelyWpn_ID")
            default: ("FelyAmr", "FelyAmr_ID")
            }
            return """
                SELECT A.\(key) AS Equipment_ID, B.Part, B.Rare, C.\(name("\(table)_Name_")) AS Name, Qty
                FROM DB_Itmto\(table) AS A
                JOIN DB_\(table) AS B ON A.\(key) = B.\(key)
                JOIN ID_\(table)_Name AS C ON A.\(key) = C.\(key)
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """
        case .decoration:
            return """
                SELECT A.Jew_ID, B.Itm_ID, C.\(name("Itm_Name_")) AS Jew_Name, Qty,
                       (SELECT count(*) FROM DB_Jew AS R WHERE R.Itm_ID = B.Itm_ID AND R.Jew_ID <= B.Jew_ID) AS Recipe,
                       (SELECT count(*) FROM DB_Jew AS R WHERE R.Itm_ID = B.Itm_ID) AS Recipes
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
        case .wyporiumGet:
            [
                .icon(Self.itemIcon(try row.int("ItmOut1_ID")), try row.string("ItmOut1_Name")),
                try Self.optionalItem(id: row.int("ItmOut2_ID"), name: row.string("ItmOut2_Name")),
                .text(Self.blankingPlaceholder(try row.string("Qst_Name"))),
            ]
        case .veggieElderGet, .veggieElderTrade:
            [
                try Self.optionalItem(id: row.int("Itm_ID"), name: row.string("Itm_Name")),
                .text(Self.blankingPlaceholder(try row.string("Loc_Name"))),
                .number(try row.int("Qty")),
                .percent(try row.double("Pct")),
            ]
        case .gathering:
            [
                .text(try row.string("Loc_Name")),
                .text(try row.string("Loc_Ara")),
                .icon("Itm_GetType_\(try row.int("Loc_GetType_ID"))", try row.string("Loc_GetType")),
                .text(try row.string("Rank")),
            ]
        case .monster:
            [
                .icon(String(format: "Mon_S_%03d", try row.int("Mon_ID")), try row.string("Mon_Name")),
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
        case .guildQuest:
            [
                .icon(String(format: "Mon_S_%03d", try row.int("Mon_ID")), try row.string("Mon_Name")),
                .text(Self.guildQuestLevel(try row.int("Rank"))),
                .icon("GidType_\(try row.int("Type"))", Self.guildQuestReward(try row.int("Type"))),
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
        case .meownsterHunters:
            [
                try Self.meownsterMonster(id: row.int("Mon_ID"), name: row.string("Mon_Name")),
                .text(try row.string("Loc_Name")),
                .text(try row.string("Rank")),
                .text(try row.string("Dist")),
                .number(try row.int("Qty")),
                .percent(try row.double("Pct")),
            ]
        case .usedInCombination:
            [
                .icon(Self.itemIcon(try row.int("ItmC_ID")), try row.string("ItmC_Name")),
                .icon(Self.itemIcon(try row.int("ItmB_ID")), try row.string("ItmB_Name")),
                .text(try row.string("Succ")),
            ]
        case .wyporiumTrade:
            [
                .icon(Self.itemIcon(try row.int("ItmIn_ID")), try row.string("ItmIn_Name")),
                try Self.optionalItem(id: row.int("ItmOut2_ID"), name: row.string("ItmOut2_Name")),
            ]
        case .weapon:
            [
                .icon(Self.equipmentIcon("Wpn", try row.int("Wpn_Type_ID"), try row.int("Rare")), try row.string("Wpn_Name")),
                .text(Self.weaponRecipe(try row.string("Type"))),
                .number(try row.int("Qty")),
            ]
        case .armor, .palicoArmor:
            [
                .icon(Self.equipmentIcon("Amr", try row.int("Part"), try row.int("Rare")), try row.string("Name")),
                .number(try row.int("Qty")),
            ]
        case .palicoWeapon:
            [
                .icon(Self.equipmentIcon("Wpn", try row.int("Part"), try row.int("Rare")), try row.string("Name")),
                .number(try row.int("Qty")),
            ]
        case .decoration:
            [
                .icon(Self.itemIcon(try row.int("Itm_ID")), try Self.decorationName(row)),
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
            return [0: try item("ItmA_ID"), 1: try item("ItmB_ID")]
        case .wyporiumGet:
            var result: [Int : Destination] = [0: try item("ItmOut1_ID")]
            if try row.int("ItmOut2_ID") > 0 {
                result[1] = try item("ItmOut2_ID")
            }
            let questID = try row.int("Qst_ID")
            if questID > 0 {
                result[2] = Destination(module: .quest, entryID: questID)
            }
            return result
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
        case .gathering:
            return [0: Destination(module: .location, entryID: try row.int("Loc_ID"), itemFilter: itemName)]
        case .monster:
            return [0: Destination(module: .monster, entryID: try row.int("Mon_ID"))]
        case .quest:
            return [0: Destination(module: .quest, entryID: try row.int("Qst_ID"))]
        case .guildQuest:
            return [0: Destination(module: .guildQuest, entryID: try row.int("Mon_ID"))]
        case .arenaQuest:
            return [0: Destination(module: .arenaQuest, entryID: try row.int("Ara_ID"))]
        case .huntersForHire:
            return [0: Destination(module: .huntersForHire, entryID: try row.int("Hfh_ID"))]
        case .meownsterHunters:
            return [0: Destination(module: .meownsterHunters, entryID: try row.int("FelyTeam_ID"))]
        case .usedInCombination:
            return [0: try item("ItmC_ID"), 1: try item("ItmB_ID")]
        case .wyporiumTrade:
            var result: [Int : Destination] = [0: try item("ItmIn_ID")]
            if try row.int("ItmOut2_ID") > 0 {
                result[1] = try item("ItmOut2_ID")
            }
            return result
        case .weapon:
            return [0: Destination(module: .weapon, entryID: try row.int("Wpn_ID"))]
        case .armor:
            return [0: Destination(module: .armor, entryID: try row.int("Equipment_ID"))]
        case .decoration:
            return [0: Destination(module: .decoration, entryID: try row.int("Jew_ID"))]
        case .palicoWeapon:
            return [0: Destination(module: .palicoWeapon, entryID: try row.int("Equipment_ID"))]
        case .palicoArmor:
            return [0: Destination(module: .palicoArmor, entryID: try row.int("Equipment_ID"))]
        }
    }

    // MARK: Formatting

    static func itemIcon(_ id: Int) -> String {
        String(format: "Itm_%04d", id)
    }

    private static func optionalItem(id: Int, name: String) -> DetailValue {
        id > 0 ? .icon(itemIcon(id), name) : .text("–")
    }

    private static func meownsterMonster(id: Int, name: String) -> DetailValue {
        id > 0 ? .icon(String(format: "Mon_S_%03d", id), name) : .text("–")
    }

    /// `Wpn_<type><rarity>` and `Amr_<part><rarity>`. Palico weapons use parts 21–22 and
    /// Palico armor uses parts 11–12.
    private static func equipmentIcon(_ prefix: String, _ kind: Int, _ rarity: Int) -> String {
        String(format: "%@_%02d%02d", prefix, kind, rarity)
    }

    private static func blankingPlaceholder(_ text: String) -> String {
        text == "---" ? "–" : text
    }

    private static func decorationName(_ row: Row) throws(DatabaseError) -> String {
        let name = try row.string("Jew_Name")
        if try row.int("Recipes") > 1 {
            let recipe = try row.int("Recipe")
            return String(localized: "\(name) (Recipe \(recipe))")
        }
        return name
    }

    /// `DB_ItmtoQst.Type`: A and B are main reward lines 1–2; C is the subquest reward.
    private static func questReward(_ type: String) -> String {
        switch type {
        case "A": String(localized: "MainQuestRewardLine1", table: "Dex")
        case "B": String(localized: "MainQuestRewardLine2", table: "Dex")
        case "C": String(localized: "SubQuestReward", table: "Dex")
        default: type
        }
    }

    /// `DB_ItmtoGid.Rank` (1…11): MH4G Guild Quest level tiers.
    private static func guildQuestLevel(_ rank: Int) -> String {
        let range = switch rank {
        case 1: "1–15"
        case 2: "16–30"
        case 3: "31–45"
        case 4: "46–60"
        case 5: "61–75"
        case 6: "76–85"
        case 7: "86–100"
        case 8: "101–115"
        case 9: "116–125"
        case 10: "126–135"
        case 11: "136–140"
        default: String(rank)
        }
        return "\(String(localized: "Level", table: "Dex")) \(range)"
    }

    /// `DB_ItmtoGid.Type`: 1 = Base Reward, 2 = Monster Reward, 3 = Line 2 Reward.
    private static func guildQuestReward(_ type: Int) -> String {
        switch type {
        case 1: String(localized: "BaseReward", table: "Dex")
        case 2: String(localized: "MonsterReward", table: "Dex")
        case 3: String(localized: "MainQuestRewardLine2", table: "Dex")
        default: String(type)
        }
    }

    /// `DB_ItmtoHfh.Type`: A = Location Reward, B = Success Reward.
    private static func huntersForHireReward(_ type: String) -> String {
        switch type {
        case "A": String(localized: "LocationReward", table: "Dex")
        case "B": String(localized: "SuccessReward", table: "Dex")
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
