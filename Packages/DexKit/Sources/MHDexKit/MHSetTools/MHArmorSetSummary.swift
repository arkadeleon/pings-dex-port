//
//  MHArmorSetSummary.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation

/// Resolved equipment, skill breakdown, defense totals, and combined crafting materials
/// for an `ArmorSet` in a given `GameLanguage`.
struct MHArmorSetSummary: Sendable {
    struct MaterialRow: Hashable, Sendable {
        let itemID: Int
        let itemName: String
        let quantity: Int

        var iconName: String {
            String(format: "Itm_%04d", itemID)
        }
    }

    let armorByPart: [ArmorPart : MHSetArmor]
    let jewelsByID: [Int : MHSetDecoration]
    let skillBreakdowns: [MHSkillCalculator.Breakdown]
    let defenseTotal: Int
    let maxDefenseTotal: Int
    let resistancesTotal: [Int]
    let materials: [MaterialRow]

    static let empty = MHArmorSetSummary(
        armorByPart: [:],
        jewelsByID: [:],
        skillBreakdowns: [],
        defenseTotal: 0,
        maxDefenseTotal: 0,
        resistancesTotal: Array(repeating: 0, count: 5),
        materials: []
    )

    func totalSlots(for slot: MHEquipmentSlot, in set: MHArmorSet) -> Int {
        switch slot {
        case .weapon:
            min(max(set.weaponSlots, 0), 3)
        case .head, .chest, .arms, .waist, .legs:
            slot.armorPart.flatMap { armorByPart[$0]?.slots } ?? 0
        case .talisman:
            min(max(set.talisman?.slots ?? 0, 0), 3)
        }
    }

    func usedSlots(for slot: MHEquipmentSlot, in set: MHArmorSet) -> Int {
        set.jewels(for: slot).reduce(0) { sum, jewelID in
            sum + (jewelsByID[jewelID]?.slots ?? 0)
        }
    }

    func remainingSlots(for slot: MHEquipmentSlot, in set: MHArmorSet) -> Int {
        max(0, totalSlots(for: slot, in: set) - usedSlots(for: slot, in: set))
    }
}

/// Loads `ArmorSetSummary` from the MH4G database.
enum MHArmorSetSummaryQueries {
    static func load(
        for set: MHArmorSet,
        in database: Database,
        language: GameLanguage,
        rules: MHSkillRules
    ) async throws(DatabaseError) -> MHArmorSetSummary {
        let allTrees = try await MHSetSkillTreeQueries.all(in: database, language: language)
        let treesByID = Dictionary(uniqueKeysWithValues: allTrees.map { ($0.id, $0) })

        let allJewels = try await MHSetDecorationQueries.all(in: database, language: language)
        let jewelsByID = Dictionary(uniqueKeysWithValues: allJewels.map { ($0.id, $0) })

        var armorByPart: [ArmorPart : MHSetArmor] = [:]
        var armorIDs: [Int] = []
        for part in ArmorPart.allCases {
            if let id = set.armorID(for: part), id > 0, let armor = try await MHSetArmorQueries.find(id, in: database, language: language) {
                armorByPart[part] = armor
                armorIDs.append(id)
            }
        }

        // Load armor skill points for equipped pieces.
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

        // Build per-slot skill point dictionaries (0=weapon .. 6=talisman).
        var slotContributions = Array(repeating: [Int : Int](), count: 7)
        for slot in MHEquipmentSlot.allCases {
            var map: [Int : Int] = [:]
            if let part = slot.armorPart, let armor = armorByPart[part] {
                for (treeID, pt) in armorSkills[armor.id] ?? [:] {
                    map[treeID, default: 0] += pt
                }
            } else if slot == .talisman, let talisman = set.talisman {
                if talisman.skillTree1ID > 0 && talisman.skillTree1Points != 0 {
                    map[talisman.skillTree1ID, default: 0] += talisman.skillTree1Points
                }
                if let tree2ID = talisman.skillTree2ID, tree2ID > 0 && talisman.skillTree2Points != 0 {
                    map[tree2ID, default: 0] += talisman.skillTree2Points
                }
            }
            for jewelID in set.jewels(for: slot) {
                if let jewel = jewelsByID[jewelID] {
                    for skill in jewel.skills {
                        map[skill.treeID, default: 0] += skill.points
                    }
                }
            }
            slotContributions[slot.rawValue] = map
        }

        let breakdowns = MHSkillCalculator.calculate(slotContributions: slotContributions, skillTrees: treesByID, rules: rules)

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

        // Combined crafting materials (matching exe's UNION ALL + SUM(Qty) over armor and jewels).
        let allJewelIDs = MHEquipmentSlot.allCases.flatMap { set.jewels(for: $0) }.filter { $0 > 0 }
        var materials: [MHArmorSetSummary.MaterialRow] = []
        if !armorIDs.isEmpty || !allJewelIDs.isEmpty {
            var subqueries: [String] = []
            var params: [SQLValue] = []
            for id in armorIDs {
                subqueries.append("SELECT Itm_ID, Qty FROM DB_ItmtoAmr WHERE Amr_ID = ?")
                params.append(SQLValue(id))
            }
            for id in allJewelIDs {
                subqueries.append("SELECT Itm_ID, Qty FROM DB_ItmtoJew WHERE Jew_ID = ?")
                params.append(SQLValue(id))
            }
            let unionSQL = subqueries.joined(separator: " UNION ALL ")
            let sql = """
                SELECT A.Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, A.Qty
                FROM (SELECT Itm_ID, SUM(Qty) AS Qty FROM (\(unionSQL)) GROUP BY Itm_ID) AS A
                JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
                ORDER BY A.Itm_ID
                """
            materials = try await database.rows(sql, params).map { row throws(DatabaseError) in
                MHArmorSetSummary.MaterialRow(
                    itemID: try row.int("Itm_ID"),
                    itemName: try row.string("Itm_Name"),
                    quantity: try row.int("Qty")
                )
            }
        }

        return MHArmorSetSummary(
            armorByPart: armorByPart,
            jewelsByID: jewelsByID,
            skillBreakdowns: breakdowns,
            defenseTotal: defTotal,
            maxDefenseTotal: maxDefTotal,
            resistancesTotal: resTotal,
            materials: materials
        )
    }
}
