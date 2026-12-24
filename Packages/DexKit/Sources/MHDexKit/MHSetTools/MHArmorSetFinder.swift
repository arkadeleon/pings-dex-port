//
//  MHArmorSetFinder.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation

/// Hunter class filter for the Armor Set Finder (`BorG`).
enum MHFinderHunterClass: Int, CaseIterable, Codable, Sendable {
    case blademaster = 1
    case gunner = 2

    var title: String {
        switch self {
        case .blademaster: String(localized: "Blademaster", bundle: .module)
        case .gunner: String(localized: "Gunner", bundle: .module)
        }
    }
}

/// Hunter gender filter for the Armor Set Finder (`MorF`).
enum MHFinderHunterGender: Int, CaseIterable, Codable, Sendable {
    case male = 1
    case female = 2

    var title: String {
        switch self {
        case .male: String(localized: "Male", bundle: .module)
        case .female: String(localized: "Female", bundle: .module)
        }
    }
}

/// A desired positive skill target (`SklTree_ID` and activation point threshold, e.g. 10, 15, 20).
struct MHSkillTarget: Hashable, Codable, Sendable {
    let treeID: Int
    let requiredPoints: Int
}

/// Complete search parameters for `ArmorSetFinder`, mirroring form `r` (`Form_Dex_Asf`).
struct MHArmorSetSearchQuery: Equatable, Sendable {
    var hunterClass: MHFinderHunterClass = .blademaster
    var gender: MHFinderHunterGender = .male
    var weaponSlots: Int = 0
    var targets: [MHSkillTarget] = []
    var talismans: [MHTalisman] = []
    var excludedArmorIDs: Set<Int> = []
    var excludedJewelIDs: Set<Int> = []
    var avoidNegativeSkills: Bool = false
    var maxResults: Int = 100
    var maxRarity: Int? = nil
}

/// Periodic progress update emitted by `ArmorSetFinder.search`.
struct MHArmorSetSearchProgress: Sendable {
    let completedBranches: Int
    let totalBranches: Int
    let resultsFound: Int

    var fractionCompleted: Double {
        guard totalBranches > 0 else { return 0 }
        return min(1.0, Double(completedBranches) / Double(totalBranches))
    }
}

/// A concrete armor set returned by `ArmorSetFinder`, ready to display or open in `ArmorSetDocument`.
struct MHArmorSetSearchResult: Hashable, Sendable {
    let armorSet: MHArmorSet
    let defense: Int
    let maxDefense: Int
    let resistances: [Int]
    let unusedSlots: Int
}

// MARK: - Preloaded Dataset

/// Immutable in-memory snapshot of armor, deduplicated decorations, and negative skill thresholds
/// loaded from `mhxx.sqlite` (matching `u1704.sql` lines 270–276).
struct MHArmorSetFinderDataset: Sendable {
    struct ArmorRecord: Sendable {
        let id: Int
        let part: ArmorPart
        let slots: Int
        let rarity: Int
        let classRestriction: Int
        let genderRestriction: Int
        let defense: Int
        let maxDefense: Int
        let resistances: [Int]
        let skills: [(treeID: Int, points: Int)]
        let isTorsoUp: Bool
        let secretArtsPoints: Int
        let talismanBoostPoints: Int
        let hasNegativeSkillPoints: Bool
    }

    struct JewelRecord: Sendable {
        let id: Int
        let itemID: Int
        let slots: Int
        let skills: [(treeID: Int, points: Int)]
        let hasNegativeSkillPoints: Bool
    }

    let armorByPart: [ArmorPart : [ArmorRecord]]
    let jewels: [JewelRecord]
    /// Highest negative activation threshold per skill tree (e.g. `-10`), from `DB_Skl WHERE Pt <= -10`.
    let negativeThresholds: [Int : Int]

    static func load(
        from database: Database,
        rules: MHSkillRules,
        excludeZeroPriceJewels: Bool
    ) async throws(DatabaseError) -> MHArmorSetFinderDataset {
        // 1. Negative skill thresholds
        var negThresholds: [Int : Int] = [:]
        for row in try await database.rows("SELECT SklTree_ID, MAX(Pt) AS MaxNeg FROM DB_Skl WHERE Pt <= -10 GROUP BY SklTree_ID") {
            let treeID = try row.int("SklTree_ID")
            let pt = try row.int("MaxNeg")
            negThresholds[treeID] = pt
        }

        // 2. Deduplicated decorations (GROUP BY Itm_ID ORDER BY Jew_ID, matching u1704.sql line 273)
        let jewelRows = try await database.rows("""
            SELECT Jew_ID, Itm_ID, Slot, SklTree1_ID, SklTree1_Pt, SklTree2_ID, SklTree2_Pt
            FROM DB_Jew
            \(excludeZeroPriceJewels ? "WHERE Price > 0" : "")
            GROUP BY Itm_ID
            ORDER BY Jew_ID
            """)
        let jewels: [JewelRecord] = try jewelRows.map { row throws(DatabaseError) in
            let id = try row.int("Jew_ID")
            let itemID = try row.int("Itm_ID")
            let slots = try row.int("Slot")
            let t1 = try row.int("SklTree1_ID")
            let p1 = try row.int("SklTree1_Pt")
            let t2 = try row.int("SklTree2_ID")
            let p2 = try row.int("SklTree2_Pt")
            var skills: [(Int, Int)] = []
            if t1 > 0 && p1 != 0 { skills.append((t1, p1)) }
            if t2 > 0 && p2 != 0 { skills.append((t2, p2)) }
            let hasNeg = skills.contains { $0.1 < 0 }
            return JewelRecord(id: id, itemID: itemID, slots: slots, skills: skills, hasNegativeSkillPoints: hasNeg)
        }

        // 3. Armor skills grouped by Amr_ID
        var skillsByArmor: [Int : [(Int, Int)]] = [:]
        for row in try await database.rows("SELECT Amr_ID, SklTree_ID, Pt FROM DB_SklTreetoAmr WHERE Amr_ID > 0") {
            let amrID = try row.int("Amr_ID")
            let treeID = try row.int("SklTree_ID")
            let pt = try row.int("Pt")
            if treeID > 0 && pt != 0 {
                skillsByArmor[amrID, default: []].append((treeID, pt))
            }
        }

        // 4. Armor pieces
        let armorRows = try await database.rows("""
            SELECT Amr_ID, Part, Slot, Rare, BorG, MorF, Def, MaxDef,
                   Res_Fire, Res_Water, Res_Thunder, Res_Ice, Res_Dragon
            FROM DB_Amr
            WHERE Amr_ID > 0
            ORDER BY Amr_ID
            """)
        var byPart: [ArmorPart : [ArmorRecord]] = [:]
        for part in ArmorPart.allCases {
            byPart[part] = []
        }

        for row in armorRows {
            let partRaw = try row.int("Part")
            guard let part = ArmorPart(rawValue: partRaw) else { continue }
            let id = try row.int("Amr_ID")
            let slots = try row.int("Slot")
            let rarity = try row.int("Rare")
            let borG = try row.int("BorG")
            let morF = try row.int("MorF")
            let def = try row.int("Def")
            let maxDef = try row.int("MaxDef")
            let res = try [
                row.int("Res_Fire"),
                row.int("Res_Water"),
                row.int("Res_Thunder"),
                row.int("Res_Ice"),
                row.int("Res_Dragon"),
            ]
            let skills = skillsByArmor[id] ?? []
            var isTorsoUp = false
            var secretArts = 0
            var talismanBoost = 0
            var hasNeg = false
            for (treeID, pt) in skills {
                if treeID == rules.torsoUpTreeID && pt > 0 { isTorsoUp = true }
                if treeID == rules.secretArtsTreeID { secretArts += pt }
                if treeID == rules.talismanBoostTreeID { talismanBoost += pt }
                if pt < 0 { hasNeg = true }
            }
            byPart[part, default: []].append(ArmorRecord(
                id: id,
                part: part,
                slots: slots,
                rarity: rarity,
                classRestriction: borG,
                genderRestriction: morF,
                defense: def,
                maxDefense: maxDef,
                resistances: res,
                skills: skills,
                isTorsoUp: isTorsoUp,
                secretArtsPoints: secretArts,
                talismanBoostPoints: talismanBoost,
                hasNegativeSkillPoints: hasNeg
            ))
        }

        return MHArmorSetFinderDataset(armorByPart: byPart, jewels: jewels, negativeThresholds: negThresholds)
    }
}

// MARK: - Search Engine

/// Pure-Swift branch-and-bound MHXX armor set finder inspired by Monster Avengers.
/// Supports Torso Up, Secret Arts (Skill +2), Talisman Boost (Double Talisman),
/// talisman pools, armor/jewel blacklists, negative-skill avoidance, and cooperative cancellation.
enum MHArmorSetFinder {
    /// Runs an armor set search off the main actor. Checks `Task.isCancelled` cooperatively
    /// and invokes `onProgress` periodically on the search task.
    static func search(
        query: MHArmorSetSearchQuery,
        dataset: MHArmorSetFinderDataset,
        rules: MHSkillRules,
        onProgress: (@Sendable (MHArmorSetSearchProgress) -> Void)? = nil
    ) async -> [MHArmorSetSearchResult] {
        // Merge duplicate target trees, keeping the highest required point threshold.
        var mergedTargets: [Int : Int] = [:]
        for target in query.targets where target.treeID > 0 && target.requiredPoints > 0 {
            mergedTargets[target.treeID] = max(mergedTargets[target.treeID] ?? 0, target.requiredPoints)
        }
        guard !mergedTargets.isEmpty, query.maxResults > 0 else { return [] }

        let targetTreeIDs = mergedTargets.keys.sorted()
        let requiredPoints = targetTreeIDs.map { mergedTargets[$0]! }
        let targetIndexByTreeID = Dictionary(uniqueKeysWithValues: targetTreeIDs.enumerated().map { ($1, $0) })

        let engine = SearchContext(
            rules: rules,
            query: query,
            dataset: dataset,
            targetTreeIDs: targetTreeIDs,
            requiredPoints: requiredPoints,
            targetIndexByTreeID: targetIndexByTreeID,
            onProgress: onProgress
        )
        return engine.run()
    }
}

// MARK: - Internal Search Context

nonisolated private final class SearchContext {
    // Search order: Chest (0), Head (1), Arms (2), Waist (3), Legs (4).
    // Choosing Chest first lets Torso Up on Head/Arms/Waist/Legs evaluate chest points immediately.
    static let searchParts: [ArmorPart] = [.chest, .head, .arms, .waist, .legs]

    struct EquivalenceGroup {
        let points: [Int]
        let secretArts: Int
        let talismanBoost: Int
        let isTorsoUp: Bool
        let slots: Int
        /// Concrete armor pieces sorted by `maxDefense` descending.
        let pieces: [MHArmorSetFinderDataset.ArmorRecord]
        let bestMaxDefense: Int
    }

    struct GroupKey: Hashable {
        let points: [Int]
        let secretArts: Int
        let talismanBoost: Int
        let isTorsoUp: Bool
        let slots: Int
    }

    struct CharmCandidate {
        let talisman: MHTalisman?
        let points: [Int]
        let secretArts: Int
        let talismanBoost: Int
        let slots: Int
    }

    struct CandidateJewel {
        let record: MHArmorSetFinderDataset.JewelRecord
        let points: [Int]
        let totalPositivePoints: Int
    }

    let rules: MHSkillRules
    let query: MHArmorSetSearchQuery
    let dataset: MHArmorSetFinderDataset
    let targetTreeIDs: [Int]
    let requiredPoints: [Int]
    let targetIndexByTreeID: [Int : Int]
    let targetCount: Int
    let onProgress: (@Sendable (MHArmorSetSearchProgress) -> Void)?

    let groupsByStep: [[EquivalenceGroup]]
    let charmCandidates: [CharmCandidate]
    let jewelSolver: JewelSolver

    // Suffix upper bounds indexed by step 0...5 (5 = past legs)
    let suffixMaxDef: [Int]
    let suffixMaxTorsoUp: [Int]
    let suffixMaxSecretArts: [Int]
    let suffixMaxTalismanBoost: [Int]
    /// For each step `s` and target `i`: max sum of non-TorsoUp armor points in `s..<5`.
    let suffixMaxNonTorsoPoints: [[Int]]
    /// For each step `s` and target `i`: max single-part non-TorsoUp point in `s..<5`.
    let partMaxNonTorsoPoints: [[Int]]
    /// Whether step `s` has at least one Torso Up equivalence group.
    let partHasTorsoUp: [Bool]
    /// Max slots available in each step `s` (0..3), used for optimistic slot upper bounds.
    let partMaxSlots: [Int]

    // Mutable search state
    var results: [MHArmorSetSearchResult] = []
    var seenSetKeys: Set<MHArmorSet> = []
    var worstTopKMaxDefense: Int = Int.min
    var chosenGroups: [EquivalenceGroup?] = Array(repeating: nil, count: 5)
    var currentCharm = CharmCandidate(talisman: nil, points: [], secretArts: 0, talismanBoost: 0, slots: 0)

    var totalBranches = 0
    var completedBranches = 0
    var nodesVisited = 0
    var cancelled = false

    init(
        rules: MHSkillRules,
        query: MHArmorSetSearchQuery,
        dataset: MHArmorSetFinderDataset,
        targetTreeIDs: [Int],
        requiredPoints: [Int],
        targetIndexByTreeID: [Int : Int],
        onProgress: (@Sendable (MHArmorSetSearchProgress) -> Void)?
    ) {
        self.rules = rules
        self.query = query
        self.dataset = dataset
        self.targetTreeIDs = targetTreeIDs
        self.requiredPoints = requiredPoints
        self.targetIndexByTreeID = targetIndexByTreeID
        self.targetCount = targetTreeIDs.count
        self.onProgress = onProgress

        // 1. Build jewel solver with dominance-pruned relevant decorations
        self.jewelSolver = JewelSolver(
            allJewels: dataset.jewels,
            excludedJewelIDs: query.excludedJewelIDs,
            targetIndexByTreeID: targetIndexByTreeID,
            targetCount: targetTreeIDs.count,
            avoidNegative: query.avoidNegativeSkills
        )

        // 2. Build equivalence groups for each part in search order
        var builtGroups: [[EquivalenceGroup]] = []
        for part in Self.searchParts {
            let rawPieces = (dataset.armorByPart[part] ?? []).filter { piece in
                if piece.classRestriction != 0 && piece.classRestriction != query.hunterClass.rawValue {
                    return false
                }
                if piece.genderRestriction != 0 && piece.genderRestriction != query.gender.rawValue {
                    return false
                }
                if query.excludedArmorIDs.contains(piece.id) {
                    return false
                }
                if let maxRarity = query.maxRarity, piece.rarity > maxRarity {
                    return false
                }
                return true
            }

            var buckets: [GroupKey : [MHArmorSetFinderDataset.ArmorRecord]] = [:]
            for piece in rawPieces {
                var pts = Array(repeating: 0, count: targetTreeIDs.count)
                for (treeID, pt) in piece.skills {
                    if let idx = targetIndexByTreeID[treeID] {
                        pts[idx] += pt
                    }
                }
                // Torso Up pieces have 0 slots and only Torso Up; chest pieces are never Torso Up.
                let isTorsoUp = (part != .chest) && piece.isTorsoUp
                let key = GroupKey(
                    points: pts,
                    secretArts: piece.secretArtsPoints,
                    talismanBoost: piece.talismanBoostPoints,
                    isTorsoUp: isTorsoUp,
                    slots: min(max(piece.slots, 0), 3)
                )
                buckets[key, default: []].append(piece)
            }

            var groups: [EquivalenceGroup] = buckets.map { key, list in
                let sortedPieces = list.sorted { lhs, rhs in
                    if lhs.maxDefense != rhs.maxDefense { return lhs.maxDefense > rhs.maxDefense }
                    if lhs.defense != rhs.defense { return lhs.defense > rhs.defense }
                    return lhs.id < rhs.id
                }
                return EquivalenceGroup(
                    points: key.points,
                    secretArts: key.secretArts,
                    talismanBoost: key.talismanBoost,
                    isTorsoUp: key.isTorsoUp,
                    slots: key.slots,
                    pieces: sortedPieces,
                    bestMaxDefense: sortedPieces[0].maxDefense
                )
            }

            // Sort groups: highest maxDefense first (with relevant skill count as tie-breaker)
            // so high-defense sets fill the top-K early and tighten defense pruning quickly.
            groups.sort { lhs, rhs in
                if lhs.bestMaxDefense != rhs.bestMaxDefense { return lhs.bestMaxDefense > rhs.bestMaxDefense }
                let lSum = lhs.points.reduce(0, +) + lhs.slots * 2
                let rSum = rhs.points.reduce(0, +) + rhs.slots * 2
                if lSum != rSum { return lSum > rSum }
                return lhs.slots > rhs.slots
            }

            // Prune groups strictly dominated by >= maxResults higher-defense pieces in another group
            // (safe even when avoidNegative is on if dominating pieces have no negative skills).
            var pruned: [EquivalenceGroup] = []
            for candidate in groups {
                let dominated = pruned.contains { other in
                    guard other.isTorsoUp == candidate.isTorsoUp,
                          other.slots >= candidate.slots,
                          other.secretArts >= candidate.secretArts,
                          other.talismanBoost >= candidate.talismanBoost else {
                        return false
                    }
                    for i in 0..<targetTreeIDs.count {
                        if other.points[i] < candidate.points[i] { return false }
                    }
                    let qualifyingCount = other.pieces.count { piece in
                        piece.maxDefense >= candidate.bestMaxDefense &&
                        (!query.avoidNegativeSkills || !piece.hasNegativeSkillPoints)
                    }
                    return qualifyingCount >= query.maxResults
                }
                if !dominated {
                    pruned.append(candidate)
                }
            }
            builtGroups.append(pruned)
        }
        self.groupsByStep = builtGroups

        // 3. Prepare talisman candidates (always include "no talisman" fallback)
        var charms: [CharmCandidate] = []
        var seenCharmKeys: Set<CharmKey> = []
        struct CharmKey: Hashable {
            let points: [Int]
            let secretArts: Int
            let talismanBoost: Int
            let slots: Int
            let hasNegative: Bool
        }

        for talisman in query.talismans {
            var pts = Array(repeating: 0, count: targetTreeIDs.count)
            var sa = 0
            var tb = 0
            var hasNeg = false
            if talisman.skillTree1ID > 0 {
                if let idx = targetIndexByTreeID[talisman.skillTree1ID] { pts[idx] += talisman.skillTree1Points }
                if talisman.skillTree1ID == rules.secretArtsTreeID { sa += talisman.skillTree1Points }
                if talisman.skillTree1ID == rules.talismanBoostTreeID { tb += talisman.skillTree1Points }
                if talisman.skillTree1Points < 0 { hasNeg = true }
            }
            if let t2 = talisman.skillTree2ID, t2 > 0 {
                if let idx = targetIndexByTreeID[t2] { pts[idx] += talisman.skillTree2Points }
                if t2 == rules.secretArtsTreeID { sa += talisman.skillTree2Points }
                if t2 == rules.talismanBoostTreeID { tb += talisman.skillTree2Points }
                if talisman.skillTree2Points < 0 { hasNeg = true }
            }
            let slots = min(max(talisman.slots, 0), 3)
            let key = CharmKey(points: pts, secretArts: sa, talismanBoost: tb, slots: slots, hasNegative: query.avoidNegativeSkills && hasNeg)
            if seenCharmKeys.insert(key).inserted {
                charms.append(CharmCandidate(talisman: talisman, points: pts, secretArts: sa, talismanBoost: tb, slots: slots))
            }
        }
        // Always include empty talisman if not already dominated by a strictly better 0-neg talisman
        let emptyPts = Array(repeating: 0, count: targetTreeIDs.count)
        let emptyKey = CharmKey(points: emptyPts, secretArts: 0, talismanBoost: 0, slots: 0, hasNegative: false)
        if seenCharmKeys.insert(emptyKey).inserted {
            charms.append(CharmCandidate(talisman: nil, points: emptyPts, secretArts: 0, talismanBoost: 0, slots: 0))
        }
        // Sort charms by total relevant points + slots descending so best charms are searched first
        charms.sort { lhs, rhs in
            let lScore = lhs.points.reduce(0, +) + lhs.slots * 2 + lhs.secretArts + lhs.talismanBoost
            let rScore = rhs.points.reduce(0, +) + rhs.slots * 2 + rhs.secretArts + rhs.talismanBoost
            return lScore > rScore
        }
        self.charmCandidates = charms

        // 4. Precompute suffix upper bounds for steps 0...5
        var sMaxDef = Array(repeating: 0, count: 6)
        var sMaxTorso = Array(repeating: 0, count: 6)
        var sMaxSA = Array(repeating: 0, count: 6)
        var sMaxTB = Array(repeating: 0, count: 6)
        var sMaxNonTorso = Array(repeating: Array(repeating: 0, count: targetTreeIDs.count), count: 6)
        var pMaxNonTorso = Array(repeating: Array(repeating: 0, count: targetTreeIDs.count), count: 5)
        var pHasTorso = Array(repeating: false, count: 5)
        var pMaxSlots = Array(repeating: 0, count: 5)

        for step in (0..<5).reversed() {
            let groups = builtGroups[step]
            let maxDef = groups.map(\.bestMaxDefense).max() ?? 0
            let hasTorso = groups.contains { $0.isTorsoUp }
            let maxSA = groups.map(\.secretArts).max() ?? 0
            let maxTB = groups.map(\.talismanBoost).max() ?? 0
            let maxSlots = groups.map(\.slots).max() ?? 0

            pHasTorso[step] = hasTorso
            pMaxSlots[step] = maxSlots
            sMaxDef[step] = sMaxDef[step + 1] + maxDef
            sMaxTorso[step] = sMaxTorso[step + 1] + (hasTorso ? 1 : 0)
            sMaxSA[step] = sMaxSA[step + 1] + max(0, maxSA)
            sMaxTB[step] = sMaxTB[step + 1] + max(0, maxTB)

            for i in 0..<targetTreeIDs.count {
                let bestNonTorso = groups.filter { !$0.isTorsoUp }.map { $0.points[i] }.max() ?? 0
                pMaxNonTorso[step][i] = max(0, bestNonTorso)
                sMaxNonTorso[step][i] = sMaxNonTorso[step + 1][i] + max(0, bestNonTorso)
            }
        }

        self.suffixMaxDef = sMaxDef
        self.suffixMaxTorsoUp = sMaxTorso
        self.suffixMaxSecretArts = sMaxSA
        self.suffixMaxTalismanBoost = sMaxTB
        self.suffixMaxNonTorsoPoints = sMaxNonTorso
        self.partMaxNonTorsoPoints = pMaxNonTorso
        self.partHasTorsoUp = pHasTorso
        self.partMaxSlots = pMaxSlots
    }

    func run() -> [MHArmorSetSearchResult] {
        let chestCount = max(1, groupsByStep[0].count)
        totalBranches = charmCandidates.count * chestCount
        completedBranches = 0

        let weaponSlots = min(max(query.weaponSlots, 0), 3)

        for charm in charmCandidates {
            if checkCancelled() { break }
            currentCharm = charm

            let chestGroups = groupsByStep[0]
            if chestGroups.isEmpty {
                completedBranches += 1
                reportProgress()
                continue
            }

            for chest in chestGroups {
                if checkCancelled() { break }
                chosenGroups[0] = chest

                // Initial points from charm + chest
                var curPts = Array(repeating: 0, count: targetCount)
                for i in 0..<targetCount {
                    curPts[i] = charm.points[i] + chest.points[i]
                }
                let curSA = charm.secretArts + chest.secretArts
                let curTB = charm.talismanBoost + chest.talismanBoost

                // Track normal slots (weapon only so far; chest & charm handled separately for multipliers)
                var normalSlotCounts = (0, 0, 0) // (count of 1-slot, 2-slot, 3-slot)
                addSlot(weaponSlots, to: &normalSlotCounts)

                dfs(
                    step: 1,
                    curPts: curPts,
                    chestPts: chest.points,
                    chestSlots: chest.slots,
                    chestSA: chest.secretArts,
                    chestTB: chest.talismanBoost,
                    curSA: curSA,
                    curTB: curTB,
                    torsoUpCount: 0,
                    normalSlotCounts: normalSlotCounts,
                    curMaxDef: chest.bestMaxDefense
                )

                completedBranches += 1
                if completedBranches % 8 == 0 || completedBranches == totalBranches {
                    reportProgress()
                }
            }
        }

        return results
    }

    private func dfs(
        step: Int,
        curPts: [Int],
        chestPts: [Int],
        chestSlots: Int,
        chestSA: Int,
        chestTB: Int,
        curSA: Int,
        curTB: Int,
        torsoUpCount: Int,
        normalSlotCounts: (Int, Int, Int),
        curMaxDef: Int
    ) {
        nodesVisited += 1
        if (nodesVisited & 0x3FF) == 0 && checkCancelled() {
            return
        }

        // Defense bound pruning once top-K is full
        if results.count >= query.maxResults && curMaxDef + suffixMaxDef[step] <= worstTopKMaxDefense {
            return
        }

        // Leaf: all 5 armor parts chosen
        if step == 5 {
            evaluateLeaf(
                curPts: curPts,
                chestSlots: chestSlots,
                curSA: curSA,
                curTB: curTB,
                torsoUpCount: torsoUpCount
            )
            return
        }

        // Optimistic upper bound pruning for remaining parts (step..<5)
        if !canReachTargetsOptimistically(
            step: step,
            curPts: curPts,
            chestPts: chestPts,
            chestSlots: chestSlots,
            chestSA: chestSA,
            chestTB: chestTB,
            curSA: curSA,
            curTB: curTB,
            torsoUpCount: torsoUpCount,
            normalSlotCounts: normalSlotCounts
        ) {
            return
        }

        let groups = groupsByStep[step]
        if groups.isEmpty {
            // Part completely blacklisted: treat as empty slot (0 def, 0 pts, 0 slots)
            chosenGroups[step] = nil
            dfs(
                step: step + 1,
                curPts: curPts,
                chestPts: chestPts,
                chestSlots: chestSlots,
                chestSA: chestSA,
                chestTB: chestTB,
                curSA: curSA,
                curTB: curTB,
                torsoUpCount: torsoUpCount,
                normalSlotCounts: normalSlotCounts,
                curMaxDef: curMaxDef
            )
            return
        }

        for group in groups {
            if cancelled { return }
            let nextMaxDef = curMaxDef + group.bestMaxDefense
            if results.count >= query.maxResults && nextMaxDef + suffixMaxDef[step + 1] <= worstTopKMaxDefense {
                // Groups are sorted by bestMaxDefense descending; all subsequent groups have <= bestMaxDefense.
                break
            }

            chosenGroups[step] = group

            var nextPts = curPts
            let nextSA: Int
            let nextTB: Int
            let nextTorsoUp: Int
            var nextNormalSlots = normalSlotCounts

            if group.isTorsoUp {
                for i in 0..<targetCount {
                    nextPts[i] += chestPts[i]
                }
                nextSA = curSA + chestSA
                nextTB = curTB + chestTB
                nextTorsoUp = torsoUpCount + 1
            } else {
                for i in 0..<targetCount {
                    nextPts[i] += group.points[i]
                }
                nextSA = curSA + group.secretArts
                nextTB = curTB + group.talismanBoost
                nextTorsoUp = torsoUpCount
                addSlot(group.slots, to: &nextNormalSlots)
            }

            dfs(
                step: step + 1,
                curPts: nextPts,
                chestPts: chestPts,
                chestSlots: chestSlots,
                chestSA: chestSA,
                chestTB: chestTB,
                curSA: nextSA,
                curTB: nextTB,
                torsoUpCount: nextTorsoUp,
                normalSlotCounts: nextNormalSlots,
                curMaxDef: nextMaxDef
            )
        }
    }

    private func canReachTargetsOptimistically(
        step: Int,
        curPts: [Int],
        chestPts: [Int],
        chestSlots: Int,
        chestSA: Int,
        chestTB: Int,
        curSA: Int,
        curTB: Int,
        torsoUpCount: Int,
        normalSlotCounts: (Int, Int, Int)
    ) -> Bool {
        // Optimistic Secret Arts (204) and Talisman Boost (205)
        let remSAFromParts = suffixMaxSecretArts[step] + (chestSA > 0 ? suffixMaxTorsoUp[step] * chestSA : 0)
        let optSecretArts = (curSA + remSAFromParts) >= 10
        let remTBFromParts = suffixMaxTalismanBoost[step] + (chestTB > 0 ? suffixMaxTorsoUp[step] * chestTB : 0)
        let optTalismanBoost = (curTB + remTBFromParts + (optSecretArts ? 2 : 0)) >= 10

        // Optimistic slot buckets for jewels
        var optNormal = normalSlotCounts
        for s in step..<5 {
            addSlot(partMaxSlots[s], to: &optNormal)
        }
        let optChestMult = 1 + torsoUpCount + suffixMaxTorsoUp[step]
        let optCharmMult = optTalismanBoost ? 2 : 1

        var totalDeficit = 0
        for i in 0..<targetCount {
            // Remaining armor contribution: for each remaining step, take max(non-torso max, torsoUp ? chestPts[i] : 0)
            var remArmor = 0
            for s in step..<5 {
                let nonTorso = partMaxNonTorsoPoints[s][i]
                if partHasTorsoUp[s] && chestPts[i] > nonTorso {
                    remArmor += chestPts[i]
                } else {
                    remArmor += nonTorso
                }
            }
            var optPts = curPts[i] + remArmor
            if optSecretArts { optPts += 2 }
            if optTalismanBoost && currentCharm.points[i] > 0 {
                optPts += currentCharm.points[i]
            }

            let deficit = requiredPoints[i] - optPts
            if deficit > 0 {
                let maxJewelPts = jewelSolver.maxSkillPoints(
                    skillIndex: i,
                    normalSlots: optNormal,
                    chestSlots: chestSlots,
                    chestMultiplier: optChestMult,
                    charmSlots: currentCharm.slots,
                    charmMultiplier: optCharmMult
                )
                if deficit > maxJewelPts {
                    return false
                }
                totalDeficit += deficit
            }
        }

        if totalDeficit > 0 {
            let maxSumJewelPts = jewelSolver.maxTotalPositivePoints(
                normalSlots: optNormal,
                chestSlots: chestSlots,
                chestMultiplier: optChestMult,
                charmSlots: currentCharm.slots,
                charmMultiplier: optCharmMult
            )
            if totalDeficit > maxSumJewelPts {
                return false
            }
        }

        return true
    }

    private func evaluateLeaf(
        curPts: [Int],
        chestSlots: Int,
        curSA: Int,
        curTB: Int,
        torsoUpCount: Int
    ) {
        let hasSecretArts = curSA >= 10
        let hasTalismanBoost = (curTB + (hasSecretArts ? 2 : 0)) >= 10

        var deficits = Array(repeating: 0, count: targetCount)
        var needsJewels = false
        for i in 0..<targetCount {
            var total = curPts[i]
            if hasTalismanBoost {
                total += currentCharm.points[i]
            }
            if hasSecretArts {
                // Note: Secret Arts (+2) applies to any tree present on the set; if a target has
                // 0 points from armor/charm, it will get points from jewels and then receive +2.
                total += 2
            }
            let d = requiredPoints[i] - total
            if d > 0 {
                deficits[i] = d
                needsJewels = true
            }
        }

        // Build per-EquipmentSlot capacities
        let weaponSlots = min(max(query.weaponSlots, 0), 3)
        let slotCapacities: [(slot: MHEquipmentSlot, capacity: Int, multiplier: Int)] = [
            (.chest, chestSlots, torsoUpCount + 1),
            (.talisman, currentCharm.slots, hasTalismanBoost ? 2 : 1),
            (.weapon, weaponSlots, 1),
            (.head, chosenGroups[1]?.slots ?? 0, 1),
            (.arms, chosenGroups[2]?.slots ?? 0, 1),
            (.waist, chosenGroups[3]?.slots ?? 0, 1),
            (.legs, chosenGroups[4]?.slots ?? 0, 1),
        ]

        let jewelAssignment: [MHEquipmentSlot : [MHArmorSetFinderDataset.JewelRecord]]
        if needsJewels {
            guard let solved = jewelSolver.solve(deficits: deficits, slotBuckets: slotCapacities) else {
                return
            }
            jewelAssignment = solved
        } else {
            jewelAssignment = [:]
        }

        // Verify Secret Arts edge case: if a target had 0 armor/charm points AND 0 jewel points,
        // Secret Arts would not have activated on that tree (unreachable since requiredPoints >= 10,
        // unless a future custom query uses requiredPoints <= 2).
        if hasSecretArts {
            for i in 0..<targetCount {
                let rawFromEquip = curPts[i] + (hasTalismanBoost ? currentCharm.points[i] : 0)
                if rawFromEquip == 0 {
                    let jewelPts = slotCapacities.reduce(0) { acc, bucket in
                        let placed = jewelAssignment[bucket.slot] ?? []
                        return acc + placed.reduce(0) { s, j in
                            s + (j.skills.first(where: { $0.treeID == targetTreeIDs[i] })?.points ?? 0) * bucket.multiplier
                        }
                    }
                    if jewelPts == 0 && requiredPoints[i] > 0 {
                        return
                    }
                }
            }
        }

        // Expand concrete armor combinations from the 5 equivalence groups in descending maxDefense order.
        expandConcreteSets(
            jewelAssignment: jewelAssignment,
            torsoUpCount: torsoUpCount,
            hasSecretArts: hasSecretArts,
            hasTalismanBoost: hasTalismanBoost
        )
    }

    private func expandConcreteSets(
        jewelAssignment: [MHEquipmentSlot : [MHArmorSetFinderDataset.JewelRecord]],
        torsoUpCount: Int,
        hasSecretArts: Bool,
        hasTalismanBoost: Bool
    ) {
        let pieceLists: [[MHArmorSetFinderDataset.ArmorRecord?]] = (0..<5).map { step in
            if let group = chosenGroups[step] {
                return group.pieces.map { Optional($0) }
            }
            return [nil]
        }

        var totalSlotCapacity = min(max(query.weaponSlots, 0), 3) + currentCharm.slots
        for step in 0..<5 {
            totalSlotCapacity += chosenGroups[step]?.slots ?? 0
        }
        let usedSlots = jewelAssignment.values.reduce(0) { sum, list in
            sum + list.reduce(0) { $0 + $1.slots }
        }
        let unusedSlots = max(0, totalSlotCapacity - usedSlots)

        var chosenPieces: [MHArmorSetFinderDataset.ArmorRecord?] = Array(repeating: nil, count: 5)

        func recurse(_ step: Int, _ curMaxDef: Int) {
            if cancelled { return }
            if step == 5 {
                if results.count >= query.maxResults && curMaxDef <= worstTopKMaxDefense {
                    return
                }
                if query.avoidNegativeSkills && triggersNegativeSkill(
                    chosenPieces: chosenPieces,
                    jewelAssignment: jewelAssignment,
                    torsoUpCount: torsoUpCount,
                    hasSecretArts: hasSecretArts,
                    hasTalismanBoost: hasTalismanBoost
                ) {
                    return
                }

                var armorSet = MHArmorSet()
                armorSet.weaponSlots = min(max(query.weaponSlots, 0), 3)
                armorSet.chestID = chosenPieces[0]?.id
                armorSet.headID = chosenPieces[1]?.id
                armorSet.armsID = chosenPieces[2]?.id
                armorSet.waistID = chosenPieces[3]?.id
                armorSet.legsID = chosenPieces[4]?.id
                armorSet.talisman = currentCharm.talisman

                for slot in MHEquipmentSlot.allCases {
                    let ids = (jewelAssignment[slot] ?? []).map(\.id)
                    armorSet.setJewels(ids, for: slot)
                }

                guard seenSetKeys.insert(armorSet).inserted else { return }

                var def = 0
                var maxDef = 0
                var res = Array(repeating: 0, count: 5)
                for piece in chosenPieces.compactMap({ $0 }) {
                    def += piece.defense
                    maxDef += piece.maxDefense
                    for i in 0..<5 {
                        res[i] += piece.resistances[i]
                    }
                }

                insertResult(MHArmorSetSearchResult(
                    armorSet: armorSet,
                    defense: def,
                    maxDefense: maxDef,
                    resistances: res,
                    unusedSlots: unusedSlots
                ))
                return
            }

            let list = pieceLists[step]
            let remBestDef = ((step + 1)..<5).reduce(0) { $0 + (chosenGroups[$1]?.bestMaxDefense ?? 0) }
            var addedForStep = 0
            for piece in list {
                let pieceMaxDef = piece?.maxDefense ?? 0
                if results.count >= query.maxResults && curMaxDef + pieceMaxDef + remBestDef <= worstTopKMaxDefense {
                    break
                }
                chosenPieces[step] = piece
                recurse(step + 1, curMaxDef + pieceMaxDef)
                addedForStep += 1
                // No need to expand more than maxResults pieces from a single equivalence group
                if !query.avoidNegativeSkills && addedForStep >= query.maxResults {
                    break
                }
            }
        }

        recurse(0, 0)
    }

    private func triggersNegativeSkill(
        chosenPieces: [MHArmorSetFinderDataset.ArmorRecord?],
        jewelAssignment: [MHEquipmentSlot : [MHArmorSetFinderDataset.JewelRecord]],
        torsoUpCount: Int,
        hasSecretArts: Bool,
        hasTalismanBoost: Bool
    ) -> Bool {
        // Accumulate all skill points across slots 0..6 (matching SkillCalculator exactly)
        var slotMaps = Array(repeating: [Int : Int](), count: 7)

        // Armor pieces: chosenPieces order is [chest, head, arms, waist, legs]
        let partSlots: [(Int, MHEquipmentSlot)] = [
            (0, .chest), (1, .head), (2, .arms), (3, .waist), (4, .legs),
        ]
        for (idx, slot) in partSlots {
            if let piece = chosenPieces[idx] {
                for (treeID, pt) in piece.skills {
                    slotMaps[slot.rawValue][treeID, default: 0] += pt
                }
            }
        }
        if let talisman = currentCharm.talisman {
            if talisman.skillTree1ID > 0 && talisman.skillTree1Points != 0 {
                slotMaps[MHEquipmentSlot.talisman.rawValue][talisman.skillTree1ID, default: 0] += talisman.skillTree1Points
            }
            if let t2 = talisman.skillTree2ID, t2 > 0 && talisman.skillTree2Points != 0 {
                slotMaps[MHEquipmentSlot.talisman.rawValue][t2, default: 0] += talisman.skillTree2Points
            }
        }
        for (slot, jewels) in jewelAssignment {
            for jewel in jewels {
                for (treeID, pt) in jewel.skills {
                    slotMaps[slot.rawValue][treeID, default: 0] += pt
                }
            }
        }

        var totals: [Int : Int] = [:]
        for slotIdx in 0..<7 {
            let mult: Int
            if slotIdx == MHEquipmentSlot.chest.rawValue {
                mult = torsoUpCount + 1
            } else if slotIdx == MHEquipmentSlot.talisman.rawValue && hasTalismanBoost {
                mult = 2
            } else {
                mult = 1
            }
            for (treeID, pt) in slotMaps[slotIdx] where treeID != rules.torsoUpTreeID {
                totals[treeID, default: 0] += pt * mult
            }
        }

        for (treeID, rawTotal) in totals {
            let finalTotal = rawTotal + (hasSecretArts ? 2 : 0)
            if let negThreshold = dataset.negativeThresholds[treeID], finalTotal <= negThreshold {
                return true
            }
        }
        return false
    }

    private func insertResult(_ candidate: MHArmorSetSearchResult) {
        let insertIndex = results.firstIndex { existing in
            if candidate.maxDefense != existing.maxDefense {
                return candidate.maxDefense > existing.maxDefense
            }
            if candidate.unusedSlots != existing.unusedSlots {
                return candidate.unusedSlots > existing.unusedSlots
            }
            return candidate.defense > existing.defense
        } ?? results.endIndex

        if insertIndex >= query.maxResults { return }
        results.insert(candidate, at: insertIndex)
        if results.count > query.maxResults {
            results.removeLast()
        }
        if results.count >= query.maxResults {
            worstTopKMaxDefense = results.last?.maxDefense ?? Int.min
        }
    }

    private func addSlot(_ size: Int, to counts: inout (Int, Int, Int)) {
        switch size {
        case 1: counts.0 += 1
        case 2: counts.1 += 1
        case 3: counts.2 += 1
        default: break
        }
    }

    private func checkCancelled() -> Bool {
        if cancelled { return true }
        if Task.isCancelled {
            cancelled = true
            return true
        }
        return false
    }

    private func reportProgress() {
        onProgress?(MHArmorSetSearchProgress(
            completedBranches: completedBranches,
            totalBranches: totalBranches,
            resultsFound: results.count
        ))
    }
}

// MARK: - Decoration Solver

nonisolated private struct JewelSolver {
    struct RelevantJewel {
        let record: MHArmorSetFinderDataset.JewelRecord
        let points: [Int]
        let totalPositive: Int
    }

    let targetCount: Int
    /// Relevant jewels indexed by target skill index (each provides > 0 for that skill), sorted by efficiency desc.
    let jewelsForSkill: [[RelevantJewel]]

    // Optimistic per-slot-size upper bounds: best points achievable from a single 1/2/3-slot piece.
    let bestFor1Slot: [Int]
    let bestFor2Slot: [Int]
    let bestFor3Slot: [Int]
    let bestTotalFor1Slot: Int
    let bestTotalFor2Slot: Int
    let bestTotalFor3Slot: Int

    init(
        allJewels: [MHArmorSetFinderDataset.JewelRecord],
        excludedJewelIDs: Set<Int>,
        targetIndexByTreeID: [Int : Int],
        targetCount: Int,
        avoidNegative: Bool
    ) {
        self.targetCount = targetCount

        var candidates: [RelevantJewel] = []
        for jewel in allJewels {
            guard !excludedJewelIDs.contains(jewel.id), (1...3).contains(jewel.slots) else { continue }
            var pts = Array(repeating: 0, count: targetCount)
            var positiveSum = 0
            for (treeID, pt) in jewel.skills {
                if let idx = targetIndexByTreeID[treeID] {
                    pts[idx] += pt
                    if pt > 0 { positiveSum += pt }
                }
            }
            if positiveSum > 0 {
                candidates.append(RelevantJewel(record: jewel, points: pts, totalPositive: positiveSum))
            }
        }

        // Dominance pruning among jewels of the same slot size
        var pruned: [RelevantJewel] = []
        for cand in candidates {
            let dominated = candidates.contains { other in
                guard other.record.id != cand.record.id,
                      other.record.slots <= cand.record.slots else {
                    return false
                }
                if avoidNegative && other.record.hasNegativeSkillPoints && !cand.record.hasNegativeSkillPoints {
                    return false
                }
                var strictlyBetter = other.record.slots < cand.record.slots
                for i in 0..<targetCount {
                    if other.points[i] < cand.points[i] { return false }
                    if other.points[i] > cand.points[i] { strictlyBetter = true }
                }
                return strictlyBetter || (other.record.id < cand.record.id && other.points == cand.points && other.record.slots == cand.record.slots)
            }
            if !dominated {
                pruned.append(cand)
            }
        }

        var bySkill = Array(repeating: [RelevantJewel](), count: targetCount)
        var m1 = Array(repeating: 0, count: targetCount)
        var m2 = Array(repeating: 0, count: targetCount)
        var m3 = Array(repeating: 0, count: targetCount)
        var sum1 = 0
        var sum2 = 0
        var sum3 = 0

        for j in pruned {
            switch j.record.slots {
            case 1: sum1 = max(sum1, j.totalPositive)
            case 2: sum2 = max(sum2, j.totalPositive)
            case 3: sum3 = max(sum3, j.totalPositive)
            default: break
            }
            for i in 0..<targetCount where j.points[i] > 0 {
                bySkill[i].append(j)
                switch j.record.slots {
                case 1: m1[i] = max(m1[i], j.points[i])
                case 2: m2[i] = max(m2[i], j.points[i])
                case 3: m3[i] = max(m3[i], j.points[i])
                default: break
                }
            }
        }

        for i in 0..<targetCount {
            // Sort by points per slot descending, then higher points first
            bySkill[i].sort { lhs, rhs in
                let lEff = Double(lhs.points[i]) / Double(lhs.record.slots)
                let rEff = Double(rhs.points[i]) / Double(rhs.record.slots)
                if lEff != rEff { return lEff > rEff }
                if lhs.points[i] != rhs.points[i] { return lhs.points[i] > rhs.points[i] }
                return lhs.record.slots < rhs.record.slots
            }
        }

        self.jewelsForSkill = bySkill
        self.bestFor1Slot = m1
        self.bestFor2Slot = (0..<targetCount).map { max(m2[$0], 2 * m1[$0]) }
        self.bestFor3Slot = (0..<targetCount).map { max(m3[$0], max(m2[$0] + m1[$0], 3 * m1[$0])) }
        self.bestTotalFor1Slot = sum1
        self.bestTotalFor2Slot = max(sum2, 2 * sum1)
        self.bestTotalFor3Slot = max(sum3, max(sum2 + sum1, 3 * sum1))
    }

    func maxSkillPoints(
        skillIndex: Int,
        normalSlots: (Int, Int, Int),
        chestSlots: Int,
        chestMultiplier: Int,
        charmSlots: Int,
        charmMultiplier: Int
    ) -> Int {
        var total = normalSlots.0 * bestFor1Slot[skillIndex]
            + normalSlots.1 * bestFor2Slot[skillIndex]
            + normalSlots.2 * bestFor3Slot[skillIndex]
        total += bestForSinglePiece(size: chestSlots, skillIndex: skillIndex) * chestMultiplier
        total += bestForSinglePiece(size: charmSlots, skillIndex: skillIndex) * charmMultiplier
        return total
    }

    func maxTotalPositivePoints(
        normalSlots: (Int, Int, Int),
        chestSlots: Int,
        chestMultiplier: Int,
        charmSlots: Int,
        charmMultiplier: Int
    ) -> Int {
        var total = normalSlots.0 * bestTotalFor1Slot
            + normalSlots.1 * bestTotalFor2Slot
            + normalSlots.2 * bestTotalFor3Slot
        total += bestTotalForSinglePiece(size: chestSlots) * chestMultiplier
        total += bestTotalForSinglePiece(size: charmSlots) * charmMultiplier
        return total
    }

    private func bestForSinglePiece(size: Int, skillIndex: Int) -> Int {
        switch size {
        case 1: bestFor1Slot[skillIndex]
        case 2: bestFor2Slot[skillIndex]
        case 3: bestFor3Slot[skillIndex]
        default: 0
        }
    }

    private func bestTotalForSinglePiece(size: Int) -> Int {
        switch size {
        case 1: bestTotalFor1Slot
        case 2: bestTotalFor2Slot
        case 3: bestTotalFor3Slot
        default: 0
        }
    }

    /// Finds a valid decoration assignment across the given equipment slot buckets.
    func solve(
        deficits: [Int],
        slotBuckets: [(slot: MHEquipmentSlot, capacity: Int, multiplier: Int)]
    ) -> [MHEquipmentSlot : [MHArmorSetFinderDataset.JewelRecord]]? {
        var remDeficits = deficits
        var remCaps = slotBuckets.map(\.capacity)
        let mults = slotBuckets.map(\.multiplier)
        var placed: [[MHArmorSetFinderDataset.JewelRecord]] = Array(repeating: [], count: slotBuckets.count)

        func canCoverRemaining() -> Bool {
            var totalDef = 0
            for i in 0..<targetCount where remDeficits[i] > 0 {
                var capPts = 0
                for b in 0..<remCaps.count where remCaps[b] > 0 {
                    capPts += bestForSinglePiece(size: remCaps[b], skillIndex: i) * mults[b]
                }
                if remDeficits[i] > capPts { return false }
                totalDef += remDeficits[i]
            }
            if totalDef > 0 {
                var capSum = 0
                for b in 0..<remCaps.count where remCaps[b] > 0 {
                    capSum += bestTotalForSinglePiece(size: remCaps[b]) * mults[b]
                }
                if totalDef > capSum { return false }
            }
            return true
        }

        func backtrack() -> Bool {
            // Pick the unsatisfied skill with fewest candidate jewels (MRV heuristic)
            var chosenSkill = -1
            var bestChoices = Int.max
            for i in 0..<targetCount where remDeficits[i] > 0 {
                let choices = jewelsForSkill[i].count
                if choices == 0 { return false }
                if choices < bestChoices {
                    bestChoices = choices
                    chosenSkill = i
                }
            }
            if chosenSkill == -1 {
                return true
            }
            if !canCoverRemaining() {
                return false
            }

            for jewel in jewelsForSkill[chosenSkill] {
                let cost = jewel.record.slots
                // Deduplicate identical (capacity, multiplier) buckets at this step to avoid symmetric branches
                var triedBucketShapes: Set<Int> = []
                // Try higher-multiplier buckets first (e.g. Torso Up chest / Talisman Boost charm),
                // then smallest fitting normal bucket to preserve 3-slot pieces for 3-slot jewels.
                let orderedBuckets = (0..<remCaps.count)
                    .filter { remCaps[$0] >= cost }
                    .sorted { lhs, rhs in
                        if mults[lhs] != mults[rhs] { return mults[lhs] > mults[rhs] }
                        return remCaps[lhs] < remCaps[rhs]
                    }

                for b in orderedBuckets {
                    let shapeKey = (mults[b] << 4) | remCaps[b]
                    if !triedBucketShapes.insert(shapeKey).inserted { continue }

                    let mult = mults[b]
                    remCaps[b] -= cost
                    placed[b].append(jewel.record)
                    for i in 0..<targetCount {
                        remDeficits[i] -= jewel.points[i] * mult
                    }

                    if backtrack() {
                        return true
                    }

                    for i in 0..<targetCount {
                        remDeficits[i] += jewel.points[i] * mult
                    }
                    placed[b].removeLast()
                    remCaps[b] += cost
                }
            }
            return false
        }

        guard backtrack() else { return nil }

        var result: [MHEquipmentSlot : [MHArmorSetFinderDataset.JewelRecord]] = [:]
        for (idx, bucket) in slotBuckets.enumerated() where !placed[idx].isEmpty {
            result[bucket.slot] = placed[idx]
        }
        return result
    }
}
