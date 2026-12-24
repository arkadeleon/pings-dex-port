//
//  RiseArmorSetSummary.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation

/// Resolved equipment, level-based skill breakdown, Rampage decoration, defense/resistance
/// totals, and combined crafting materials for an `ArmorSet`.
struct RiseArmorSetSummary: Sendable {
    struct MaterialRow: Hashable, Sendable {
        let itemID: Int
        let itemName: String
        let icon: Int
        let color: Int
        let quantity: Int

        var iconName: String {
            String(format: "Itm_%03d_%02d", icon, color)
        }
    }

    let armorByPart: [ArmorPart : RiseSetArmor]
    let decorationsByID: [Int : RiseSetDecoration]
    let rampageDecorationsByID: [Int : RiseSetRampageDecoration]
    let skillTreeNamesByID: [Int : String]
    let skillBreakdowns: [RiseSkillCalculator.Breakdown]
    let rampageDecoration: RiseSetRampageDecoration?
    let defenseTotal: Int
    let maxDefenseTotal: Int
    let resistancesTotal: [Int]
    let materials: [MaterialRow]

    static let empty = RiseArmorSetSummary(
        armorByPart: [:],
        decorationsByID: [:],
        rampageDecorationsByID: [:],
        skillTreeNamesByID: [:],
        skillBreakdowns: [],
        rampageDecoration: nil,
        defenseTotal: 0,
        maxDefenseTotal: 0,
        resistancesTotal: Array(repeating: 0, count: 5),
        materials: []
    )

    func slotLevels(for slot: RiseEquipmentSlot, in set: RiseArmorSet) -> SlotLevels {
        switch slot {
        case .weapon:
            set.weaponSlotLevels
        case .head, .chest, .arms, .waist, .legs:
            slot.armorPart.flatMap { armorByPart[$0]?.slotLevels } ?? SlotLevels(0, 0, 0)
        case .talisman:
            set.talisman?.slotLevels ?? SlotLevels(0, 0, 0)
        }
    }
}

/// Async loader computing `ArmorSetSummary` from `mhrs.sqlite`.
enum RiseArmorSetSummaryQuery {
    static func load(
        for set: RiseArmorSet,
        in database: Database,
        language: GameLanguage,
        hasRankColumn: Bool,
        supportsRampageDecorations: Bool
    ) async throws(DatabaseError) -> RiseArmorSetSummary {
        let trees = try await RiseSetSkillTreeQueries.all(in: database, language: language)
        let decorations = try await RiseSetDecorationQueries.all(in: database, language: language)
        let rampageDecorations = supportsRampageDecorations ? try await RiseSetRampageDecorationQueries.all(in: database, language: language) : []
        let treesByID = Dictionary(uniqueKeysWithValues: trees.map { ($0.id, $0) })
        let treeNamesByID = Dictionary(uniqueKeysWithValues: trees.map { ($0.id, $0.name) })
        let decorationsByID = Dictionary(uniqueKeysWithValues: decorations.map { ($0.id, $0) })
        let rampageDecorationsByID = Dictionary(uniqueKeysWithValues: rampageDecorations.map { ($0.id, $0) })

        var armorByPart: [ArmorPart : RiseSetArmor] = [:]
        var armorIDs: [Int] = []
        for part in ArmorPart.allCases {
            if let id = set.armorID(for: part), id > 0, let armor = try await RiseSetArmorQueries.find(id, in: database, language: language, hasRankColumn: hasRankColumn) {
                armorByPart[part] = armor
                armorIDs.append(id)
            }
        }

        // Load armor skill levels for equipped pieces.
        var armorSkills: [Int : [Int : Int]] = [:]
        if !armorIDs.isEmpty {
            let placeholders = armorIDs.map { _ in "?" }.joined(separator: ",")
            let rows = try await database.rows(
                "SELECT Amr_ID, SklTree_ID, Pt FROM DB_SklTreetoAmr WHERE Amr_ID IN (\(placeholders))",
                armorIDs.map(SQLValue.init)
            )
            for row in rows {
                let amrID = try row.int("Amr_ID")
                let treeID = try row.int("SklTree_ID")
                let pt = try row.int("Pt")
                armorSkills[amrID, default: [:]][treeID, default: 0] += pt
            }
        }

        // Build per-slot skill level contributions (0 = weapon … 6 = talisman).
        var slotContributions = Array(repeating: [Int : Int](), count: 7)
        for slot in RiseEquipmentSlot.allCases {
            var map: [Int : Int] = [:]
            if let part = slot.armorPart, let armor = armorByPart[part] {
                for (treeID, pt) in armorSkills[armor.id] ?? [:] {
                    map[treeID, default: 0] += pt
                }
            } else if slot == .talisman, let talisman = set.talisman {
                if talisman.skillTree1ID > 0 && talisman.skillTree1Level > 0 {
                    map[talisman.skillTree1ID, default: 0] += talisman.skillTree1Level
                }
                if let tree2ID = talisman.skillTree2ID, tree2ID > 0 && talisman.skillTree2Level > 0 {
                    map[tree2ID, default: 0] += talisman.skillTree2Level
                }
            }
            for decorationID in set.decorations(for: slot).compactMap(\.self) {
                if let decoration = decorationsByID[decorationID] {
                    map[decoration.skillTreeID, default: 0] += decoration.skillLevel
                }
            }
            slotContributions[slot.rawValue] = map
        }

        let breakdowns = RiseSkillCalculator.calculate(slotContributions: slotContributions, skillTrees: treesByID)
        let rampageDecoration = set.weaponRampageDecorationID.flatMap { rampageDecorationsByID[$0] }

        var defTotal = 0
        var maxDefTotal = 0
        var resTotal = Array(repeating: 0, count: 5)
        for part in ArmorPart.allCases {
            if let armor = armorByPart[part] {
                defTotal += armor.defense
                maxDefTotal += armor.maxDefense
                for i in 0..<5 where i < armor.resistances.count {
                    resTotal[i] += armor.resistances[i]
                }
            }
        }

        // Combined crafting materials across equipped armor, decorations, and Rampage decoration.
        let allDecorationIDs = RiseEquipmentSlot.allCases.flatMap { set.decorations(for: $0).compactMap(\.self) }.filter { $0 > 0 }
        let rampageDcoID = supportsRampageDecorations ? set.weaponRampageDecorationID.flatMap { $0 > 0 ? $0 : nil } : nil
        var materials: [RiseArmorSetSummary.MaterialRow] = []
        if !armorIDs.isEmpty || !allDecorationIDs.isEmpty || rampageDcoID != nil {
            var subqueries: [String] = []
            var params: [SQLValue] = []
            for id in armorIDs {
                subqueries.append("SELECT Itm_ID, Qty FROM DB_ItmtoAmr WHERE Amr_ID = ?")
                params.append(SQLValue(id))
            }
            for id in allDecorationIDs {
                subqueries.append("SELECT Itm_ID, Qty FROM DB_ItmtoDco WHERE Dco_ID = ?")
                params.append(SQLValue(id))
            }
            if let rampageDcoID {
                subqueries.append("SELECT Itm_ID, Qty FROM DB_ItmtoRampDco WHERE RampDco_ID = ?")
                params.append(SQLValue(rampageDcoID))
            }
            let unionSQL = subqueries.joined(separator: " UNION ALL ")
            let sql = """
                SELECT A.Itm_ID, I.Icon, I.Color, B.\(language.column("Itm_Name_")) AS Itm_Name, A.Qty
                FROM (SELECT Itm_ID, SUM(Qty) AS Qty FROM (\(unionSQL)) GROUP BY Itm_ID) AS A
                JOIN DB_Itm AS I ON A.Itm_ID = I.Itm_ID
                JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
                ORDER BY A.Itm_ID
                """
            materials = try await database.rows(sql, params).map { row throws(DatabaseError) in
                RiseArmorSetSummary.MaterialRow(
                    itemID: try row.int("Itm_ID"),
                    itemName: try row.string("Itm_Name"),
                    icon: try row.int("Icon"),
                    color: try row.int("Color"),
                    quantity: try row.int("Qty")
                )
            }
        }

        return RiseArmorSetSummary(
            armorByPart: armorByPart,
            decorationsByID: decorationsByID,
            rampageDecorationsByID: rampageDecorationsByID,
            skillTreeNamesByID: treeNamesByID,
            skillBreakdowns: breakdowns,
            rampageDecoration: rampageDecoration,
            defenseTotal: defTotal,
            maxDefenseTotal: maxDefTotal,
            resistancesTotal: resTotal,
            materials: materials
        )
    }
}
