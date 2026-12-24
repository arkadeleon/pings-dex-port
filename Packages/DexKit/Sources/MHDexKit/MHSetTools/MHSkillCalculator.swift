//
//  MHSkillCalculator.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/23.
//

import Foundation

/// Pure-Swift skill point aggregator for an armor set, handling Torso Up and optional
/// MHXX-style Secret Arts (Skill +2) and Talisman Boost (Double Talisman) rules.
public enum MHSkillCalculator {
    struct Breakdown: Hashable, Sendable {
        let treeID: Int
        let treeName: String
        /// Raw points per `EquipmentSlot` (`0 = weapon ... 6 = talisman`).
        let slotPoints: [Int]
        let total: Int
        let activatedSkill: MHSetSkillTree.Skill?
    }

    /// Computes skill totals and activated skills from per-slot skill point dictionaries
    /// (`slotContributions.count == 7`, ordered by `EquipmentSlot.rawValue`).
    static func calculate(
        slotContributions: [[Int : Int]],
        skillTrees: [Int : MHSetSkillTree],
        rules: MHSkillRules
    ) -> [Breakdown] {
        var pointsByTree: [Int : [Int]] = [:]
        for slotIndex in 0..<min(slotContributions.count, 7) {
            for (treeID, points) in slotContributions[slotIndex] where treeID > 0 && points != 0 {
                var row = pointsByTree[treeID] ?? Array(repeating: 0, count: 7)
                row[slotIndex] += points
                pointsByTree[treeID] = row
            }
        }

        let torsoUpCount = max(0, (rules.torsoUpTreeID.flatMap { pointsByTree[$0] } ?? []).reduce(0, +))

        // Base sum per tree after Torso Up multiplies chest points (slot 2).
        var totalsAfterTorsoUp: [Int : Int] = [:]
        for (treeID, rawSlots) in pointsByTree {
            if treeID == rules.torsoUpTreeID {
                totalsAfterTorsoUp[treeID] = rawSlots.reduce(0, +)
            } else {
                let multipliedChest = rawSlots[2] * (torsoUpCount + 1)
                let sum = rawSlots[0] + rawSlots[1] + multipliedChest + rawSlots[3] + rawSlots[4] + rawSlots[5] + rawSlots[6]
                totalsAfterTorsoUp[treeID] = sum
            }
        }

        let hasSecretArts = (rules.secretArtsTreeID.flatMap { totalsAfterTorsoUp[$0] } ?? 0) >= 10
        let talismanBoostWithSecretArts = (rules.talismanBoostTreeID.flatMap { totalsAfterTorsoUp[$0] } ?? 0) + (hasSecretArts ? 2 : 0)
        let hasTalismanBoost = talismanBoostWithSecretArts >= 10

        var breakdowns: [Breakdown] = []
        breakdowns.reserveCapacity(pointsByTree.count)

        for (treeID, rawSlots) in pointsByTree {
            let tree = skillTrees[treeID]
            let treeName = tree?.name ?? String(localized: "Skill Tree #\(treeID)", bundle: .module)

            let total: Int
            if treeID == rules.torsoUpTreeID {
                total = rawSlots.reduce(0, +)
            } else {
                var value = totalsAfterTorsoUp[treeID] ?? 0
                if hasTalismanBoost {
                    value += rawSlots[6]
                }
                if hasSecretArts {
                    value += 2
                }
                total = value
            }

            let activated = activatedSkill(for: treeID, total: total, tree: tree, rules: rules)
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

    private static func activatedSkill(for treeID: Int, total: Int, tree: MHSetSkillTree?, rules: MHSkillRules) -> MHSetSkillTree.Skill? {
        guard let tree else { return nil }
        if treeID == rules.torsoUpTreeID {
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
