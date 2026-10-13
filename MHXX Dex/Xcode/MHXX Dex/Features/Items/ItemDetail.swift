//
//  ItemDetail.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/10.
//

import Foundation

/// One row in an item detail section: what the item relates to, and how.
nonisolated struct ItemDetailRow: Identifiable, Hashable, Sendable {
    let id: Int
    var iconName: String?
    let title: String
    var subtitle: String?
    var value: String?
    /// The monster this row links to, if any.
    var monsterID: Monster.ID?
    /// The quest this row links to, if any.
    var questID: Quest.ID?
    /// The location this row links to, if any.
    var locationID: Location.ID?
    /// The arena quest this row links to, if any.
    var arenaQuestID: ArenaQuest.ID?
    /// The Palico weapon this row links to, if any.
    var palicoWeaponID: PalicoWeapon.ID?
    /// The Palico armor piece this row links to, if any.
    var palicoArmorID: PalicoArmor.ID?
}

/// The sections of the Windows app's item form (`d`), one per grid.
nonisolated enum ItemDetailSection: CaseIterable, Identifiable, Sendable {
    case combination
    case usedInCombination
    case veggieElderGet
    case veggieElderTrade
    case gathering
    case monster
    case quest
    case huntersForHire
    case arenaQuest
    case meownsterHunters
    case weapon
    case armor
    case decoration
    case palicoWeapon
    case palicoArmor
    case kinsect

    var id: Self { self }
}

/// Loads the rows for each item detail section, following form `d`'s queries.
nonisolated enum ItemDetailQuery {
    static func rows(
        for section: ItemDetailSection,
        itemID: Item.ID,
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [ItemDetailRow] {
        let id = [SQLValue(itemID)]
        func name(_ prefix: String) -> String { language.column(prefix: prefix) }

        var rows: [Row]
        switch section {
        case .combination:
            rows = try await database.rows("""
                SELECT A.ItmA_ID, B.\(name("Itm_Name_")) AS ItmA_Name, A.ItmB_ID, C.\(name("Itm_Name_")) AS ItmB_Name, Succ, Qty
                FROM DB_ItmtoCbo AS A
                JOIN ID_Itm_Name AS B ON A.ItmA_ID = B.Itm_ID
                JOIN ID_Itm_Name AS C ON A.ItmB_ID = C.Itm_ID
                WHERE A.ItmC_ID = ? ORDER BY A.Cbo_ID
                """, id)
            return try rows.enumerated().map { index, row throws(DatabaseError) in
                ItemDetailRow(
                    id: index,
                    iconName: itemIcon(try row.int("ItmA_ID")),
                    title: "\(try row.string("ItmA_Name")) + \(try row.string("ItmB_Name"))",
                    value: "\(try row.string("Succ")) ×\(try row.int("Qty"))"
                )
            }

        case .usedInCombination:
            rows = try await database.rows("""
                SELECT A.ItmC_ID, B.\(name("Itm_Name_")) AS ItmC_Name, C.\(name("Itm_Name_")) AS ItmB_Name, Succ
                FROM DB_ItmtoCboU AS A
                JOIN ID_Itm_Name AS B ON A.ItmC_ID = B.Itm_ID
                JOIN ID_Itm_Name AS C ON A.ItmB_ID = C.Itm_ID
                WHERE A.ItmA_ID = ? ORDER BY A.Cbo_ID
                """, id)
            return try rows.enumerated().map { index, row throws(DatabaseError) in
                ItemDetailRow(
                    id: index,
                    iconName: itemIcon(try row.int("ItmC_ID")),
                    title: try row.string("ItmC_Name"),
                    subtitle: "+ \(try row.string("ItmB_Name"))",
                    value: try row.string("Succ")
                )
            }

        case .veggieElderGet, .veggieElderTrade:
            // Get: trade something else to receive this item. Trade: give this item away.
            let (match, other) = section == .veggieElderGet ? ("ItmOut_ID", "ItmIn_ID") : ("ItmIn_ID", "ItmOut_ID")
            rows = try await database.rows("""
                SELECT A.\(other) AS Other_ID, B.\(name("Itm_Name_")) AS Other_Name, Pct, C.\(name("Loc_Name_")) AS Loc_Name
                FROM DB_ItmtoVet AS A
                JOIN ID_Itm_Name AS B ON A.\(other) = B.Itm_ID
                JOIN ID_Loc_Name AS C ON A.Loc_ID = C.Loc_ID
                WHERE A.\(match) = ? ORDER BY A.Vet_ID
                """, id)
            return try rows.enumerated().map { index, row throws(DatabaseError) in
                ItemDetailRow(
                    id: index,
                    iconName: itemIcon(try row.int("Other_ID")),
                    title: try row.string("Other_Name"),
                    subtitle: placeholderAsNil(try row.string("Loc_Name")),
                    value: percent(try row.double("Pct"))
                )
            }

        case .gathering:
            rows = try await database.rows("""
                SELECT D.\(name("Rank_")) AS Rank, A.Loc_ID, B.\(name("Loc_Name_")) AS Loc_Name, C.\(name("Loc_Ara_")) AS Loc_Ara, A.Loc_GetType_ID
                FROM DB_ItmtoLoc AS A
                JOIN ID_Loc_Name AS B ON A.Loc_ID = B.Loc_ID
                JOIN ID_Loc_Ara AS C ON A.Loc_Ara_ID = C.Loc_Ara_ID
                JOIN ID_Rank AS D ON A.Rank_ID = D.Rank_ID
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """, id)
            return try rows.enumerated().map { index, row throws(DatabaseError) in
                ItemDetailRow(
                    id: index,
                    iconName: "Itm_GetType_\(try row.int("Loc_GetType_ID"))",
                    title: try row.string("Loc_Name"),
                    subtitle: try row.string("Loc_Ara"),
                    value: try row.string("Rank"),
                    locationID: try row.int("Loc_ID")
                )
            }

        case .monster:
            rows = try await database.rows("""
                SELECT A.Mon_ID, B.\(name("Mon_Name_")) AS Mon_Name, C.\(name("Mon_GetItmType_")) AS GetType,
                       D.\(name("Rank_")) AS Rank, Qty, Pct
                FROM DB_ItmtoMon AS A
                JOIN ID_Mon_Name AS B ON A.Mon_ID = B.Mon_ID
                JOIN ID_Mon_GetItmType AS C ON A.Mon_GetItmType_ID = C.Mon_GetItmType_ID
                JOIN ID_Rank AS D ON A.Rank_ID = D.Rank_ID
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """, id)
            return try rows.enumerated().map { index, row throws(DatabaseError) in
                ItemDetailRow(
                    id: index,
                    iconName: String(format: "Mon_S_%03d", try row.int("Mon_ID")),
                    title: try row.string("Mon_Name"),
                    subtitle: "\(try row.string("Rank")) · \(try row.string("GetType"))",
                    value: quantityAndPercent(try row.int("Qty"), try row.double("Pct")),
                    monsterID: try row.int("Mon_ID")
                )
            }

        case .quest:
            rows = try await database.rows("""
                SELECT A.Qst_ID, C.\(name("Qst_Name_")) AS Qst_Name, D.\(name("Qst_Lv_")) AS Qst_Lv, Type, Qty, Pct
                FROM DB_ItmtoQst AS A
                JOIN DB_Qst AS B ON A.Qst_ID = B.Qst_ID
                JOIN ID_Qst_Name AS C ON A.Qst_ID = C.Qst_ID
                JOIN ID_Qst_Lv AS D ON B.Qst_Lv_ID = D.Qst_Lv_ID
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """, id)
            return try rows.enumerated().map { index, row throws(DatabaseError) in
                ItemDetailRow(
                    id: index,
                    title: try row.string("Qst_Name"),
                    subtitle: "\(try row.string("Qst_Lv")) · \(questRewardLine(try row.string("Type")))",
                    value: quantityAndPercent(try row.int("Qty"), try row.double("Pct")),
                    questID: try row.int("Qst_ID")
                )
            }

        case .huntersForHire:
            rows = try await database.rows("""
                SELECT C.\(name("Hfh_Name_")) AS Hfh_Name, D.\(name("Qst_Lv_")) AS Hfh_Lv, Type, Qty, Pct
                FROM DB_ItmtoHfh AS A
                JOIN DB_Hfh AS B ON A.Hfh_ID = B.Hfh_ID
                JOIN ID_Hfh_Name AS C ON A.Hfh_ID = C.Hfh_ID
                JOIN ID_Qst_Lv AS D ON B.Lv_ID = D.Qst_Lv_ID
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """, id)
            return try rows.enumerated().map { index, row throws(DatabaseError) in
                ItemDetailRow(
                    id: index,
                    title: try row.string("Hfh_Name"),
                    subtitle: "\(try row.string("Hfh_Lv")) · \(huntersForHireReward(try row.string("Type")))",
                    value: quantityAndPercent(try row.int("Qty"), try row.double("Pct"))
                )
            }

        case .arenaQuest:
            rows = try await database.rows("""
                SELECT A.Ara_ID, B.\(name("Ara_Name_")) AS Ara_Name, Qty, Pct
                FROM DB_Ara_Itm AS A JOIN ID_Ara_Name AS B ON A.Ara_ID = B.Ara_ID
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """, id)
            return try rows.enumerated().map { index, row throws(DatabaseError) in
                ItemDetailRow(
                    id: index,
                    title: try row.string("Ara_Name"),
                    value: quantityAndPercent(try row.int("Qty"), try row.double("Pct")),
                    arenaQuestID: try row.int("Ara_ID")
                )
            }

        case .meownsterHunters:
            rows = try await database.rows("""
                SELECT C.\(name("PeliTeam_Zone_")) AS Zone, B.\(name("Rank_")) AS Rank, Qty, Pct
                FROM DB_ItmtoPeliTeam AS A
                JOIN ID_Rank AS B ON A.Rank_ID = B.Rank_ID
                JOIN ID_PeliTeam_Zone AS C ON A.Zone_ID = C.PeliTeam_Zone_ID
                WHERE A.Itm_ID = ? ORDER BY A.PeliTeam_ID
                """, id)
            return try rows.enumerated().map { index, row throws(DatabaseError) in
                ItemDetailRow(
                    id: index,
                    title: try row.string("Zone"),
                    subtitle: try row.string("Rank"),
                    value: quantityAndPercent(try row.int("Qty"), try row.double("Pct"))
                )
            }

        case .weapon:
            rows = try await database.rows("""
                SELECT B.Wpn_Type_ID, B.Rare, C.\(name("Wpn_Name_")) AS Wpn_Name, Type, Qty
                FROM DB_ItmtoWpn AS A
                JOIN DB_Wpn AS B ON A.Wpn_ID = B.Wpn_ID
                JOIN ID_Wpn_Name AS C ON A.Wpn_ID = C.Wpn_ID
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """, id)
            return try rows.enumerated().map { index, row throws(DatabaseError) in
                ItemDetailRow(
                    id: index,
                    iconName: equipmentIcon("Wpn", try row.int("Wpn_Type_ID"), try row.int("Rare")),
                    title: try row.string("Wpn_Name"),
                    subtitle: weaponRecipe(try row.string("Type")),
                    value: "×\(try row.int("Qty"))"
                )
            }

        case .armor, .palicoWeapon, .palicoArmor:
            let (table, key, prefix, icon) = switch section {
            case .armor: ("Amr", "Amr_ID", "Amr_Name_", "Amr")
            case .palicoWeapon: ("PeliWpn", "PeliWpn_ID", "PeliWpn_Name_", "Wpn")
            default: ("PeliAmr", "PeliAmr_ID", "PeliAmr_Name_", "Amr")
            }
            rows = try await database.rows("""
                SELECT A.\(key) AS Equipment_ID, B.Part, B.Rare, C.\(name(prefix)) AS Name, Qty
                FROM DB_Itmto\(table) AS A
                JOIN DB_\(table) AS B ON A.\(key) = B.\(key)
                JOIN ID_\(table)_Name AS C ON A.\(key) = C.\(key)
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """, id)
            return try rows.enumerated().map { index, row throws(DatabaseError) in
                let equipmentID = try row.int("Equipment_ID")
                return ItemDetailRow(
                    id: index,
                    iconName: equipmentIcon(icon, try row.int("Part"), try row.int("Rare")),
                    title: try row.string("Name"),
                    value: "×\(try row.int("Qty"))",
                    palicoWeaponID: section == .palicoWeapon ? equipmentID : nil,
                    palicoArmorID: section == .palicoArmor ? equipmentID : nil
                )
            }

        case .decoration:
            rows = try await database.rows("""
                SELECT B.Itm_ID, C.\(name("Itm_Name_")) AS Jew_Name, Qty
                FROM DB_ItmtoJew AS A
                JOIN DB_Jew AS B ON A.Jew_ID = B.Jew_ID
                JOIN ID_Itm_Name AS C ON B.Itm_ID = C.Itm_ID
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """, id)
            return try rows.enumerated().map { index, row throws(DatabaseError) in
                ItemDetailRow(
                    id: index,
                    iconName: itemIcon(try row.int("Itm_ID")),
                    title: try row.string("Jew_Name"),
                    value: "×\(try row.int("Qty"))"
                )
            }

        case .kinsect:
            rows = try await database.rows("""
                SELECT B.\(name("ISKinsect_Name_")) AS Name, Qty
                FROM DB_ItmtoISKinsect AS A JOIN ID_ISKinsect_Name AS B ON A.ISKinsect_ID = B.ISKinsect_ID
                WHERE A.Itm_ID = ? ORDER BY A.ID
                """, id)
            return try rows.enumerated().map { index, row throws(DatabaseError) in
                ItemDetailRow(id: index, title: try row.string("Name"), value: "×\(try row.int("Qty"))")
            }
        }
    }

    // MARK: - Formatting

    /// The database uses `---` (ID -1) for "none" or "any".
    private static func placeholderAsNil(_ text: String) -> String? {
        text == "---" ? nil : text
    }

    private static func itemIcon(_ id: Int) -> String {
        String(format: "Itm_%04d", id)
    }

    /// `Wpn_<type><rarity>` / `Amr_<part><rarity>`, as the Windows app builds them.
    private static func equipmentIcon(_ prefix: String, _ kind: Int, _ rarity: Int) -> String {
        String(format: "%@_%02d%02d", prefix, kind, rarity)
    }

    private static func percent(_ fraction: Double) -> String {
        fraction.formatted(.percent.precision(.fractionLength(0...1)))
    }

    private static func quantityAndPercent(_ quantity: Int, _ fraction: Double) -> String {
        "×\(quantity)  \(percent(fraction))"
    }

    /// `DB_ItmtoQst.Type`, labelled in the Windows app's order: line 1, line 2, sub quest, line 3.
    private static func questRewardLine(_ type: String) -> String {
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

    /// `DB_ItmtoWpn.Type`: P = produce (create), U = upgrade.
    private static func weaponRecipe(_ type: String) -> String {
        switch type {
        case "P": String(localized: "Produce", table: "Dex")
        case "U": String(localized: "Upgrade", table: "Dex")
        default: type
        }
    }
}
