//
//  SkillCalculator.swift
//  MH4G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import Foundation

/// Pure-Swift skill point aggregator for an MH4G armor set, handling Torso Up (`SklTree_ID = 1`).
enum SkillCalculator {
    static let torsoUpTreeID = 1

    struct Breakdown: Hashable, Sendable {
        let treeID: Int
        let treeName: String
        /// Raw points per `EquipmentSlot` (`0 = weapon ... 6 = talisman`).
        let slotPoints: [Int]
        let total: Int
        let activatedSkill: SkillTree.Skill?
    }

    /// Computes skill totals and activated skills from per-slot skill point dictionaries
    /// (`slotContributions.count == 7`, ordered by `EquipmentSlot.rawValue`).
    static func calculate(
        slotContributions: [[Int : Int]],
        skillTrees: [Int : SkillTree]
    ) -> [Breakdown] {
        var pointsByTree: [Int : [Int]] = [:]
        for slotIndex in 0..<min(slotContributions.count, 7) {
            for (treeID, points) in slotContributions[slotIndex] where treeID > 0 && points != 0 {
                var row = pointsByTree[treeID] ?? Array(repeating: 0, count: 7)
                row[slotIndex] += points
                pointsByTree[treeID] = row
            }
        }

        let torsoUpCount = max(0, (pointsByTree[torsoUpTreeID] ?? []).reduce(0, +))

        var breakdowns: [Breakdown] = []
        breakdowns.reserveCapacity(pointsByTree.count)

        for (treeID, rawSlots) in pointsByTree {
            let tree = skillTrees[treeID]
            let treeName = tree?.name ?? String(localized: "Skill Tree #\(treeID)")

            let total: Int
            if treeID == torsoUpTreeID {
                total = rawSlots.reduce(0, +)
            } else {
                let multipliedChest = rawSlots[2] * (torsoUpCount + 1)
                total = rawSlots[0] + rawSlots[1] + multipliedChest + rawSlots[3] + rawSlots[4] + rawSlots[5] + rawSlots[6]
            }

            let activated = activatedSkill(for: treeID, total: total, tree: tree)
            breakdowns.append(Breakdown(
                treeID: treeID,
                treeName: treeName,
                slotPoints: rawSlots,
                total: total,
                activatedSkill: activated
            ))
        }

        return breakdowns.sorted { lhs, rhs in
            let lhsActive = lhs.activatedSkill != nil
            let rhsActive = rhs.activatedSkill != nil
            if lhsActive != rhsActive {
                return lhsActive
            }
            if lhs.total != rhs.total {
                return lhs.total > rhs.total
            }
            return lhs.treeID < rhs.treeID
        }
    }

    private static func activatedSkill(for treeID: Int, total: Int, tree: SkillTree?) -> SkillTree.Skill? {
        guard let tree else { return nil }
        if treeID == torsoUpTreeID {
            return total > 0 ? tree.skills.first : nil
        }
        if total >= 10 {
            return tree.skills
                .filter { $0.points > 0 && $0.points <= total }
                .max { $0.points < $1.points }
        }
        if total <= -10 {
            return tree.skills
                .filter { $0.points < 0 && $0.points >= total }
                .min { $0.points < $1.points }
        }
        return nil
    }
}
