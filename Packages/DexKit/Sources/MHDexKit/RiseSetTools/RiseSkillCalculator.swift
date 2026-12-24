//
//  RiseSkillCalculator.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/22.
//

import Foundation

/// Pure-Swift level-based skill aggregator for a Rise / Sunbreak armor set.
enum RiseSkillCalculator {
    struct Breakdown: Hashable, Sendable {
        let treeID: Int
        let treeName: String
        let treeColor: Int
        let maxLevel: Int
        /// Raw levels contributed per `EquipmentSlot` (`0 = weapon … 6 = talisman`).
        let slotLevels: [Int]
        let rawTotal: Int
        let activeLevel: Int
        let activeDescription: String

        var iconName: String {
            String(format: "SklTree_%02d", treeColor)
        }

        var isOvercapped: Bool {
            rawTotal > maxLevel
        }

        var isMaxed: Bool {
            activeLevel >= maxLevel && maxLevel > 0
        }

        var levelText: String {
            if isOvercapped {
                return "\(activeLevel)/\(maxLevel) (+\(rawTotal - maxLevel))"
            }
            return "\(activeLevel)/\(maxLevel)"
        }
    }

    /// Computes active levels and per-slot breakdowns from per-slot skill level maps
    /// (`slotContributions.count == 7`, ordered by `EquipmentSlot.rawValue`).
    static func calculate(
        slotContributions: [[Int : Int]],
        skillTrees: [Int : RiseSetSkillTree]
    ) -> [Breakdown] {
        var levelsByTree: [Int : [Int]] = [:]
        for slotIndex in 0..<min(slotContributions.count, 7) {
            for (treeID, level) in slotContributions[slotIndex] where treeID > 0 && level > 0 {
                var row = levelsByTree[treeID] ?? Array(repeating: 0, count: 7)
                row[slotIndex] += level
                levelsByTree[treeID] = row
            }
        }

        var breakdowns: [Breakdown] = []
        breakdowns.reserveCapacity(levelsByTree.count)

        for (treeID, rawSlots) in levelsByTree {
            let rawTotal = rawSlots.reduce(0, +)
            let tree = skillTrees[treeID]
            let treeName = tree?.name ?? String(localized: "Skill Tree #\(treeID)", bundle: .module)
            let maxLevel = tree?.maxLevel ?? rawTotal
            let activeLevel = min(rawTotal, maxLevel)
            let activeDescription = tree?.levels.first(where: { $0.level == activeLevel })?.description ?? ""

            breakdowns.append(Breakdown(
                treeID: treeID,
                treeName: treeName,
                treeColor: tree?.color ?? 1,
                maxLevel: maxLevel,
                slotLevels: rawSlots,
                rawTotal: rawTotal,
                activeLevel: activeLevel,
                activeDescription: activeDescription
            ))
        }

        return breakdowns.sorted { lhs, rhs in
            if lhs.activeLevel != rhs.activeLevel {
                return lhs.activeLevel > rhs.activeLevel
            }
            if lhs.rawTotal != rhs.rawTotal {
                return lhs.rawTotal > rhs.rawTotal
            }
            return lhs.treeID < rhs.treeID
        }
    }
}
