//
//  RiseArmorSetFinder.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation

/// Hunter gender filter for the Armor Set Finder (`MorF`).
enum RiseFinderHunterGender: Int, CaseIterable, Codable, Sendable {
    case male = 1
    case female = 2

    var title: String {
        switch self {
        case .male: String(localized: "Male", bundle: .module)
        case .female: String(localized: "Female", bundle: .module)
        }
    }
}

/// Maximum armor rank filter (`DB_Amr.Rank`: 1 Low, 2 High, 3 Master).
enum RiseFinderMaxRank: Int, CaseIterable, Codable, Sendable {
    case low = 1
    case high = 2
    case master = 3

    var title: String {
        switch self {
        case .low: String(localized: "Low Rank", bundle: .module)
        case .high: String(localized: "High Rank", bundle: .module)
        case .master: String(localized: "Master Rank", bundle: .module)
        }
    }
}

/// A desired skill level target (`SklTree_ID` and required level `1…MaxLv`).
struct RiseSkillTarget: Hashable, Codable, Sendable {
    let treeID: Int
    let requiredLevel: Int
}

/// Complete search parameters for the Rise / Sunbreak Armor Set Finder.
struct RiseArmorSetSearchQuery: Equatable, Sendable {
    var gender: RiseFinderHunterGender = .male
    var maxRank: RiseFinderMaxRank = .master
    var weaponSlot1: Int = 0
    var weaponSlot2: Int = 0
    var weaponSlot3: Int = 0
    var targets: [RiseSkillTarget] = []
    var talismans: [RiseTalisman] = []
    var excludedArmorIDs: Set<Int> = []
    var excludedDecorationIDs: Set<Int> = []
    var maxResults: Int = 100

    var weaponSlotLevels: SlotLevels {
        let sorted = [weaponSlot1, weaponSlot2, weaponSlot3].sorted(by: >)
        return SlotLevels(sorted[0], sorted[1], sorted[2])
    }
}

/// Periodic progress update emitted by `ArmorSetFinder.search`.
struct RiseArmorSetSearchProgress: Sendable {
    let completedBranches: Int
    let totalBranches: Int
    let resultsFound: Int

    var fractionCompleted: Double {
        guard totalBranches > 0 else { return 0 }
        return min(1.0, Double(completedBranches) / Double(totalBranches))
    }
}

/// A concrete armor set returned by `ArmorSetFinder`, ready to display or open in `ArmorSetDocument`.
struct RiseArmorSetSearchResult: Hashable, Sendable {
    let armorSet: RiseArmorSet
    let defense: Int
    let maxDefense: Int
    let resistances: [Int]
    /// Count of remaining empty sockets across the entire set.
    let unusedSockets: Int
    /// Sum of slot levels of remaining empty sockets (e.g. an empty Lv4 socket = 4).
    let unusedSlotWeight: Int
}

// MARK: - Preloaded Dataset

/// Immutable in-memory snapshot of valid MHRS armor pieces and decorations loaded from `mhrs.sqlite`.
struct RiseArmorSetFinderDataset: Sendable {
    struct ArmorRecord: Sendable {
        let id: Int
        let part: ArmorPart
        let rankID: Int
        let rarity: Int
        let genderRestriction: Int
        let slot1: Int
        let slot2: Int
        let slot3: Int
        let defense: Int
        let maxDefense: Int
        let resistances: [Int]
        let skills: [(treeID: Int, level: Int)]

        var slotHistogram: RiseSlotHistogram {
            RiseSlotHistogram(slot1, slot2, slot3)
        }
    }

    struct DecorationRecord: Sendable {
        let id: Int
        let slot: Int
        let skillTreeID: Int
        let skillLevel: Int
    }

    let armorByPart: [ArmorPart : [ArmorRecord]]
    let decorations: [DecorationRecord]
}

enum ArmorSetFinderDatasetQuery {
    static func load(from database: Database) async throws(DatabaseError) -> RiseArmorSetFinderDataset {
        let decoRows = try await database.rows("""
            SELECT Dco_ID, Slot, SklTree1_ID, SklTree1_Pt
            FROM DB_Dco
            WHERE Valid = 1
            ORDER BY Dco_ID
            """)
        let decorations: [RiseArmorSetFinderDataset.DecorationRecord] = try decoRows.map { row throws(DatabaseError) in
            RiseArmorSetFinderDataset.DecorationRecord(
                id: try row.int("Dco_ID"),
                slot: try row.int("Slot"),
                skillTreeID: try row.int("SklTree1_ID"),
                skillLevel: try row.int("SklTree1_Pt")
            )
        }

        var skillsByArmor: [Int : [(Int, Int)]] = [:]
        for row in try await database.rows("SELECT Amr_ID, SklTree_ID, Pt FROM DB_SklTreetoAmr WHERE Amr_ID > 0") {
            let amrID = try row.int("Amr_ID")
            let treeID = try row.int("SklTree_ID")
            let pt = try row.int("Pt")
            if treeID > 0 && pt > 0 {
                skillsByArmor[amrID, default: []].append((treeID, pt))
            }
        }

        let armorRows = try await database.rows("""
            SELECT Amr_ID, Part, Rank, Rare, MorF, Slot1, Slot2, Slot3, Def, MaxDef,
                   Res_Fire, Res_Water, Res_Thunder, Res_Ice, Res_Dragon
            FROM DB_Amr
            WHERE Valid = 1
            ORDER BY Amr_ID
            """)
        var byPart: [ArmorPart : [RiseArmorSetFinderDataset.ArmorRecord]] = [:]
        for part in ArmorPart.allCases {
            byPart[part] = []
        }

        for row in armorRows {
            let partRaw = try row.int("Part")
            guard let part = ArmorPart(rawValue: partRaw) else { continue }
            let id = try row.int("Amr_ID")
            let res = try [
                row.int("Res_Fire"),
                row.int("Res_Water"),
                row.int("Res_Thunder"),
                row.int("Res_Ice"),
                row.int("Res_Dragon"),
            ]
            byPart[part, default: []].append(RiseArmorSetFinderDataset.ArmorRecord(
                id: id,
                part: part,
                rankID: try row.int("Rank"),
                rarity: try row.int("Rare"),
                genderRestriction: try row.int("MorF"),
                slot1: try row.int("Slot1"),
                slot2: try row.int("Slot2"),
                slot3: try row.int("Slot3"),
                defense: try row.int("Def"),
                maxDefense: try row.int("MaxDef"),
                resistances: res,
                skills: skillsByArmor[id] ?? []
            ))
        }

        return RiseArmorSetFinderDataset(armorByPart: byPart, decorations: decorations)
    }
}

// MARK: - Tiered Slot Histogram (Lv1…Lv4)

/// Counts of available Lv1, Lv2, Lv3, and Lv4 decoration sockets.
struct RiseSlotHistogram: Hashable, Sendable {
    var lv1: Int
    var lv2: Int
    var lv3: Int
    var lv4: Int

    var totalSockets: Int {
        lv1 + lv2 + lv3 + lv4
    }

    var totalWeight: Int {
        lv1 + lv2 * 2 + lv3 * 3 + lv4 * 4
    }

    /// Number of sockets capable of holding a decoration of size `minLevel` (`1…4`).
    func countAtLeast(_ minLevel: Int) -> Int {
        switch minLevel {
        case 1: lv1 + lv2 + lv3 + lv4
        case 2: lv2 + lv3 + lv4
        case 3: lv3 + lv4
        case 4: lv4
        default: 0
        }
    }

    /// True if every cumulative tail count `countAtLeast(k)` is `>= other.countAtLeast(k)`.
    func dominates(_ other: RiseSlotHistogram) -> Bool {
        lv4 >= other.lv4
            && (lv3 + lv4) >= (other.lv3 + other.lv4)
            && (lv2 + lv3 + lv4) >= (other.lv2 + other.lv3 + other.lv4)
            && totalSockets >= other.totalSockets
    }

    mutating func add(_ other: RiseSlotHistogram) {
        lv1 += other.lv1
        lv2 += other.lv2
        lv3 += other.lv3
        lv4 += other.lv4
    }

    static func + (lhs: RiseSlotHistogram, rhs: RiseSlotHistogram) -> RiseSlotHistogram {
        RiseSlotHistogram(lv1: lhs.lv1 + rhs.lv1, lv2: lhs.lv2 + rhs.lv2, lv3: lhs.lv3 + rhs.lv3, lv4: lhs.lv4 + rhs.lv4)
    }

    /// Componentwise maximum of two histograms (used for optimistic upper bounds).
    static func maxComponentwise(_ lhs: RiseSlotHistogram, _ rhs: RiseSlotHistogram) -> RiseSlotHistogram {
        RiseSlotHistogram(
            lv1: max(lhs.lv1, rhs.lv1),
            lv2: max(lhs.lv2, rhs.lv2),
            lv3: max(lhs.lv3, rhs.lv3),
            lv4: max(lhs.lv4, rhs.lv4)
        )
    }

    init(lv1: Int = 0, lv2: Int = 0, lv3: Int = 0, lv4: Int = 0) {
        self.lv1 = lv1
        self.lv2 = lv2
        self.lv3 = lv3
        self.lv4 = lv4
    }

    init(_ s1: Int, _ s2: Int, _ s3: Int) {
        var c1 = 0, c2 = 0, c3 = 0, c4 = 0
        for s in [s1, s2, s3] {
            switch s {
            case 1: c1 += 1
            case 2: c2 += 1
            case 3: c3 += 1
            case 4: c4 += 1
            default: break
            }
        }
        self.lv1 = c1
        self.lv2 = c2
        self.lv3 = c3
        self.lv4 = c4
    }
}

// MARK: - Search Engine

/// Pure-Swift branch-and-bound armor set finder for Rise / Sunbreak tiered slots (Lv1–4)
/// and level-based skills. Supports talisman pools, armor/decoration blacklists, and
/// cooperative `Task.isCancelled` cancellation.
enum RiseArmorSetFinder {
    static func search(
        query: RiseArmorSetSearchQuery,
        dataset: RiseArmorSetFinderDataset,
        onProgress: (@Sendable (RiseArmorSetSearchProgress) -> Void)? = nil
    ) async -> [RiseArmorSetSearchResult] {
        var mergedTargets: [Int : Int] = [:]
        for target in query.targets where target.treeID > 0 && target.requiredLevel > 0 {
            mergedTargets[target.treeID] = max(mergedTargets[target.treeID] ?? 0, target.requiredLevel)
        }
        guard !mergedTargets.isEmpty, query.maxResults > 0 else { return [] }

        let targetTreeIDs = mergedTargets.keys.sorted()
        let requiredLevels = targetTreeIDs.map { mergedTargets[$0]! }
        let targetIndexByTreeID = Dictionary(uniqueKeysWithValues: targetTreeIDs.enumerated().map { ($1, $0) })

        let engine = SearchContext(
            query: query,
            dataset: dataset,
            targetTreeIDs: targetTreeIDs,
            requiredLevels: requiredLevels,
            targetIndexByTreeID: targetIndexByTreeID,
            onProgress: onProgress
        )
        return engine.run()
    }
}

// MARK: - Internal Search Context

nonisolated private final class SearchContext {
    static let searchParts: [ArmorPart] = [.head, .chest, .arms, .waist, .legs]

    struct EquivalenceGroup {
        let levels: [Int]
        let slots: RiseSlotHistogram
        /// Concrete armor pieces sorted by `maxDefense` descending.
        let pieces: [RiseArmorSetFinderDataset.ArmorRecord]
        let bestMaxDefense: Int
    }

    struct GroupKey: Hashable {
        let levels: [Int]
        let slots: RiseSlotHistogram
    }

    struct CharmCandidate {
        let talisman: RiseTalisman?
        let levels: [Int]
        let slots: RiseSlotHistogram
    }

    let query: RiseArmorSetSearchQuery
    let targetTreeIDs: [Int]
    let requiredLevels: [Int]
    let targetCount: Int
    let onProgress: (@Sendable (RiseArmorSetSearchProgress) -> Void)?

    let groupsByStep: [[EquivalenceGroup]]
    let charmCandidates: [CharmCandidate]
    let decoSolver: TieredDecorationSolver

    // Suffix upper bounds indexed by step 0...5
    let suffixMaxDef: [Int]
    let suffixMaxLevels: [[Int]]
    /// Optimistic upper bound on remaining sockets at each tier `1…4` for `step..<5`.
    let suffixMaxSlots: [RiseSlotHistogram]

    var results: [RiseArmorSetSearchResult] = []
    var seenSetKeys: Set<RiseArmorSet> = []
    var worstTopKMaxDefense: Int = Int.min
    var chosenGroups: [EquivalenceGroup?] = Array(repeating: nil, count: 5)
    var currentCharm = CharmCandidate(talisman: nil, levels: [], slots: RiseSlotHistogram())

    var totalBranches = 0
    var completedBranches = 0
    var nodesVisited = 0
    var cancelled = false

    init(
        query: RiseArmorSetSearchQuery,
        dataset: RiseArmorSetFinderDataset,
        targetTreeIDs: [Int],
        requiredLevels: [Int],
        targetIndexByTreeID: [Int : Int],
        onProgress: (@Sendable (RiseArmorSetSearchProgress) -> Void)?
    ) {
        self.query = query
        self.targetTreeIDs = targetTreeIDs
        self.requiredLevels = requiredLevels
        self.targetCount = targetTreeIDs.count
        self.onProgress = onProgress

        self.decoSolver = TieredDecorationSolver(
            allDecorations: dataset.decorations,
            excludedDecorationIDs: query.excludedDecorationIDs,
            targetIndexByTreeID: targetIndexByTreeID,
            targetCount: targetTreeIDs.count
        )

        // 1. Build equivalence groups for each armor part
        var builtGroups: [[EquivalenceGroup]] = []
        for part in Self.searchParts {
            let rawPieces = (dataset.armorByPart[part] ?? []).filter { piece in
                if piece.rankID > query.maxRank.rawValue { return false }
                // MorF: 1 male, 2 female, 3 both
                if piece.genderRestriction != 3 && piece.genderRestriction != query.gender.rawValue { return false }
                if query.excludedArmorIDs.contains(piece.id) { return false }
                return true
            }

            var buckets: [GroupKey : [RiseArmorSetFinderDataset.ArmorRecord]] = [:]
            for piece in rawPieces {
                var levels = Array(repeating: 0, count: targetTreeIDs.count)
                for (treeID, lv) in piece.skills {
                    if let idx = targetIndexByTreeID[treeID] {
                        levels[idx] += lv
                    }
                }
                let key = GroupKey(levels: levels, slots: piece.slotHistogram)
                buckets[key, default: []].append(piece)
            }

            var groups: [EquivalenceGroup] = buckets.map { key, list in
                let sortedPieces = list.sorted { lhs, rhs in
                    if lhs.maxDefense != rhs.maxDefense { return lhs.maxDefense > rhs.maxDefense }
                    if lhs.defense != rhs.defense { return lhs.defense > rhs.defense }
                    return lhs.id < rhs.id
                }
                return EquivalenceGroup(
                    levels: key.levels,
                    slots: key.slots,
                    pieces: sortedPieces,
                    bestMaxDefense: sortedPieces[0].maxDefense
                )
            }

            groups.sort { lhs, rhs in
                if lhs.bestMaxDefense != rhs.bestMaxDefense { return lhs.bestMaxDefense > rhs.bestMaxDefense }
                let lScore = lhs.levels.reduce(0, +) * 3 + lhs.slots.totalWeight
                let rScore = rhs.levels.reduce(0, +) * 3 + rhs.slots.totalWeight
                return lScore > rScore
            }

            // Pareto dominance pruning: drop any group strictly dominated by >= maxResults higher-def pieces
            var pruned: [EquivalenceGroup] = []
            for candidate in groups {
                let dominated = pruned.contains { other in
                    guard other.slots.dominates(candidate.slots) else { return false }
                    for i in 0..<targetTreeIDs.count {
                        if other.levels[i] < candidate.levels[i] { return false }
                    }
                    let qualifying = other.pieces.count { $0.maxDefense >= candidate.bestMaxDefense }
                    return qualifying >= query.maxResults
                }
                if !dominated {
                    pruned.append(candidate)
                }
            }
            builtGroups.append(pruned)
        }
        self.groupsByStep = builtGroups

        // 2. Prepare deduplicated talisman candidates (+ no-talisman fallback)
        struct CharmKey: Hashable {
            let levels: [Int]
            let slots: RiseSlotHistogram
        }
        var charms: [CharmCandidate] = []
        var seenCharms: Set<CharmKey> = []

        for talisman in query.talismans {
            var levels = Array(repeating: 0, count: targetTreeIDs.count)
            if talisman.skillTree1ID > 0, let idx = targetIndexByTreeID[talisman.skillTree1ID] {
                levels[idx] += talisman.skillTree1Level
            }
            if let t2 = talisman.skillTree2ID, t2 > 0, let idx = targetIndexByTreeID[t2] {
                levels[idx] += talisman.skillTree2Level
            }
            let s = talisman.slotLevels
            let hist = RiseSlotHistogram(s.slot1, s.slot2, s.slot3)
            let key = CharmKey(levels: levels, slots: hist)
            if seenCharms.insert(key).inserted {
                charms.append(CharmCandidate(talisman: talisman, levels: levels, slots: hist))
            }
        }

        let emptyLevels = Array(repeating: 0, count: targetTreeIDs.count)
        let emptyKey = CharmKey(levels: emptyLevels, slots: RiseSlotHistogram())
        if seenCharms.insert(emptyKey).inserted {
            charms.append(CharmCandidate(talisman: nil, levels: emptyLevels, slots: RiseSlotHistogram()))
        }

        charms.sort { lhs, rhs in
            let lScore = lhs.levels.reduce(0, +) * 3 + lhs.slots.totalWeight
            let rScore = rhs.levels.reduce(0, +) * 3 + rhs.slots.totalWeight
            return lScore > rScore
        }
        self.charmCandidates = charms

        // 3. Precompute suffix upper bounds for steps 0...5
        var sMaxDef = Array(repeating: 0, count: 6)
        var sMaxLevels = Array(repeating: Array(repeating: 0, count: targetTreeIDs.count), count: 6)
        var sMaxSlots = Array(repeating: RiseSlotHistogram(), count: 6)

        for step in (0..<5).reversed() {
            let groups = builtGroups[step]
            let maxDef = groups.map(\.bestMaxDefense).max() ?? 0
            sMaxDef[step] = sMaxDef[step + 1] + maxDef

            for i in 0..<targetTreeIDs.count {
                let bestLv = groups.map { $0.levels[i] }.max() ?? 0
                sMaxLevels[step][i] = sMaxLevels[step + 1][i] + bestLv
            }

            // Optimistic per-part slot counts: take componentwise max of cumulative slot counts
            // so `countAtLeast(k)` is guaranteed >= every group in this part.
            let maxL4 = groups.map { $0.slots.lv4 }.max() ?? 0
            let maxL3Plus = groups.map { $0.slots.lv3 + $0.slots.lv4 }.max() ?? 0
            let maxL2Plus = groups.map { $0.slots.lv2 + $0.slots.lv3 + $0.slots.lv4 }.max() ?? 0
            let maxTotal = groups.map { $0.slots.totalSockets }.max() ?? 0
            let partBound = RiseSlotHistogram(
                lv1: max(0, maxTotal - maxL2Plus),
                lv2: max(0, maxL2Plus - maxL3Plus),
                lv3: max(0, maxL3Plus - maxL4),
                lv4: maxL4
            )
            sMaxSlots[step] = sMaxSlots[step + 1] + partBound
        }

        self.suffixMaxDef = sMaxDef
        self.suffixMaxLevels = sMaxLevels
        self.suffixMaxSlots = sMaxSlots
    }

    func run() -> [RiseArmorSetSearchResult] {
        let firstCount = max(1, groupsByStep[0].count)
        totalBranches = charmCandidates.count * firstCount
        completedBranches = 0

        let weaponSlots = query.weaponSlotLevels
        let weaponHist = RiseSlotHistogram(weaponSlots.slot1, weaponSlots.slot2, weaponSlots.slot3)

        for charm in charmCandidates {
            if checkCancelled() { break }
            currentCharm = charm

            let headGroups = groupsByStep[0]
            if headGroups.isEmpty {
                chosenGroups[0] = nil
                dfs(
                    step: 1,
                    curLevels: charm.levels,
                    curSlots: weaponHist + charm.slots,
                    curMaxDef: 0
                )
                completedBranches += 1
                reportProgress()
                continue
            }

            for head in headGroups {
                if checkCancelled() { break }
                chosenGroups[0] = head

                var curLevels = Array(repeating: 0, count: targetCount)
                for i in 0..<targetCount {
                    curLevels[i] = charm.levels[i] + head.levels[i]
                }
                let curSlots = weaponHist + charm.slots + head.slots

                dfs(
                    step: 1,
                    curLevels: curLevels,
                    curSlots: curSlots,
                    curMaxDef: head.bestMaxDefense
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
        curLevels: [Int],
        curSlots: RiseSlotHistogram,
        curMaxDef: Int
    ) {
        nodesVisited += 1
        if (nodesVisited & 0x3FF) == 0 && checkCancelled() {
            return
        }

        if results.count >= query.maxResults && curMaxDef + suffixMaxDef[step] <= worstTopKMaxDefense {
            return
        }

        if step == 5 {
            evaluateLeaf(curLevels: curLevels, curSlots: curSlots)
            return
        }

        // Optimistic upper bound pruning for remaining parts
        let optSlots = curSlots + suffixMaxSlots[step]
        var optDeficits = Array(repeating: 0, count: targetCount)
        var anyDeficit = false
        for i in 0..<targetCount {
            let deficit = requiredLevels[i] - (curLevels[i] + suffixMaxLevels[step][i])
            if deficit > 0 {
                optDeficits[i] = deficit
                anyDeficit = true
            }
        }
        if anyDeficit && !decoSolver.canCoverOptimistically(deficits: optDeficits, available: optSlots) {
            return
        }

        let groups = groupsByStep[step]
        if groups.isEmpty {
            chosenGroups[step] = nil
            dfs(step: step + 1, curLevels: curLevels, curSlots: curSlots, curMaxDef: curMaxDef)
            return
        }

        for group in groups {
            if cancelled { return }
            let nextMaxDef = curMaxDef + group.bestMaxDefense
            if results.count >= query.maxResults && nextMaxDef + suffixMaxDef[step + 1] <= worstTopKMaxDefense {
                break
            }

            chosenGroups[step] = group
            var nextLevels = curLevels
            for i in 0..<targetCount {
                nextLevels[i] += group.levels[i]
            }
            dfs(
                step: step + 1,
                curLevels: nextLevels,
                curSlots: curSlots + group.slots,
                curMaxDef: nextMaxDef
            )
        }
    }

    private func evaluateLeaf(curLevels: [Int], curSlots: RiseSlotHistogram) {
        var deficits = Array(repeating: 0, count: targetCount)
        var needsDecos = false
        for i in 0..<targetCount {
            let d = requiredLevels[i] - curLevels[i]
            if d > 0 {
                deficits[i] = d
                needsDecos = true
            }
        }

        let placedDecos: [RiseArmorSetFinderDataset.DecorationRecord]
        let remainingSlots: RiseSlotHistogram
        if needsDecos {
            guard let solved = decoSolver.solve(deficits: deficits, available: curSlots) else {
                return
            }
            placedDecos = solved.decorations
            remainingSlots = solved.remaining
        } else {
            placedDecos = []
            remainingSlots = curSlots
        }

        expandConcreteSets(placedDecorations: placedDecos, remainingSlots: remainingSlots)
    }

    private func expandConcreteSets(
        placedDecorations: [RiseArmorSetFinderDataset.DecorationRecord],
        remainingSlots: RiseSlotHistogram
    ) {
        let pieceLists: [[RiseArmorSetFinderDataset.ArmorRecord?]] = (0..<5).map { step in
            if let group = chosenGroups[step] {
                return group.pieces.map { Optional($0) }
            }
            return [nil]
        }

        let unusedSockets = remainingSlots.totalSockets
        let unusedSlotWeight = remainingSlots.totalWeight
        var chosenPieces: [RiseArmorSetFinderDataset.ArmorRecord?] = Array(repeating: nil, count: 5)

        func recurse(_ step: Int, _ curMaxDef: Int) {
            if cancelled { return }
            if step == 5 {
                if results.count >= query.maxResults && curMaxDef <= worstTopKMaxDefense {
                    return
                }

                let weaponSlots = query.weaponSlotLevels
                var armorSet = RiseArmorSet()
                armorSet.weaponSlot1 = weaponSlots.slot1
                armorSet.weaponSlot2 = weaponSlots.slot2
                armorSet.weaponSlot3 = weaponSlots.slot3
                armorSet.headID = chosenPieces[0]?.id
                armorSet.chestID = chosenPieces[1]?.id
                armorSet.armsID = chosenPieces[2]?.id
                armorSet.waistID = chosenPieces[3]?.id
                armorSet.legsID = chosenPieces[4]?.id
                armorSet.talisman = currentCharm.talisman

                assignDecorations(placedDecorations, to: &armorSet, pieces: chosenPieces)

                guard seenSetKeys.insert(armorSet).inserted else { return }

                var def = 0
                var maxDef = 0
                var res = Array(repeating: 0, count: 5)
                for piece in chosenPieces.compactMap(\.self) {
                    def += piece.defense
                    maxDef += piece.maxDefense
                    for i in 0..<5 {
                        res[i] += piece.resistances[i]
                    }
                }

                insertResult(RiseArmorSetSearchResult(
                    armorSet: armorSet,
                    defense: def,
                    maxDefense: maxDef,
                    resistances: res,
                    unusedSockets: unusedSockets,
                    unusedSlotWeight: unusedSlotWeight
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
                if addedForStep >= query.maxResults {
                    break
                }
            }
        }

        recurse(0, 0)
    }

    /// Maps solved decorations (sorted largest-slot first) onto the smallest fitting concrete sockets
    /// across weapon, armor pieces, and talisman.
    private func assignDecorations(
        _ decorations: [RiseArmorSetFinderDataset.DecorationRecord],
        to armorSet: inout RiseArmorSet,
        pieces: [RiseArmorSetFinderDataset.ArmorRecord?]
    ) {
        guard !decorations.isEmpty else { return }

        struct SocketRef {
            let slot: RiseEquipmentSlot
            let socketIndex: Int
            let capacity: Int
        }

        var availableSockets: [SocketRef] = []
        let wSlots = armorSet.weaponSlotLevels.slots
        for i in 0..<3 where wSlots[i] > 0 {
            availableSockets.append(SocketRef(slot: .weapon, socketIndex: i, capacity: wSlots[i]))
        }
        let partSlots: [(Int, RiseEquipmentSlot)] = [(0, .head), (1, .chest), (2, .arms), (3, .waist), (4, .legs)]
        for (idx, equipSlot) in partSlots {
            if let piece = pieces[idx] {
                let caps = [piece.slot1, piece.slot2, piece.slot3]
                for i in 0..<3 where caps[i] > 0 {
                    availableSockets.append(SocketRef(slot: equipSlot, socketIndex: i, capacity: caps[i]))
                }
            }
        }
        if let talisman = armorSet.talisman {
            let tSlots = talisman.slotLevels.slots
            for i in 0..<3 where tSlots[i] > 0 {
                availableSockets.append(SocketRef(slot: .talisman, socketIndex: i, capacity: tSlots[i]))
            }
        }

        // Place largest decorations first into the smallest fitting socket (exact best-fit).
        let sortedDecos = decorations.sorted { $0.slot > $1.slot }
        var used = Array(repeating: false, count: availableSockets.count)

        for deco in sortedDecos {
            var bestIdx: Int?
            var bestCap = Int.max
            for i in availableSockets.indices where !used[i] {
                let cap = availableSockets[i].capacity
                if cap >= deco.slot && cap < bestCap {
                    bestCap = cap
                    bestIdx = i
                    if cap == deco.slot { break }
                }
            }
            if let idx = bestIdx {
                used[idx] = true
                let ref = availableSockets[idx]
                armorSet.setDecoration(deco.id, at: ref.socketIndex, in: ref.slot)
            }
        }
    }

    private func insertResult(_ candidate: RiseArmorSetSearchResult) {
        let insertIndex = results.firstIndex { existing in
            if candidate.maxDefense != existing.maxDefense {
                return candidate.maxDefense > existing.maxDefense
            }
            if candidate.unusedSlotWeight != existing.unusedSlotWeight {
                return candidate.unusedSlotWeight > existing.unusedSlotWeight
            }
            if candidate.unusedSockets != existing.unusedSockets {
                return candidate.unusedSockets > existing.unusedSockets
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

    private func checkCancelled() -> Bool {
        if cancelled { return true }
        if Task.isCancelled {
            cancelled = true
            return true
        }
        return false
    }

    private func reportProgress() {
        onProgress?(RiseArmorSetSearchProgress(
            completedBranches: completedBranches,
            totalBranches: totalBranches,
            resultsFound: results.count
        ))
    }
}

// MARK: - Tiered Decoration Solver (Lv1–4)

nonisolated private struct TieredDecorationSolver {
    struct Solution {
        let decorations: [RiseArmorSetFinderDataset.DecorationRecord]
        let remaining: RiseSlotHistogram
    }

    let targetCount: Int
    /// Dominance-pruned decorations for each target skill `i`, sorted by `skillLevel` desc then `slot` asc.
    let decosForSkill: [[RiseArmorSetFinderDataset.DecorationRecord]]
    /// Maximum single-decoration level for target skill `i` achievable in a socket of size `1…4`.
    let maxGainByTier: [[Int]]
    /// Smallest decoration slot size available for target skill `i` (or `Int.max` if none).
    let minSlotForSkill: [Int]
    /// Best level achievable per single socket across any target skill (for quick aggregate bound).
    let maxGainAnySkill: [Int]

    init(
        allDecorations: [RiseArmorSetFinderDataset.DecorationRecord],
        excludedDecorationIDs: Set<Int>,
        targetIndexByTreeID: [Int : Int],
        targetCount: Int
    ) {
        self.targetCount = targetCount

        var grouped = Array(repeating: [RiseArmorSetFinderDataset.DecorationRecord](), count: targetCount)
        for deco in allDecorations {
            guard !excludedDecorationIDs.contains(deco.id),
                  (1...4).contains(deco.slot),
                  deco.skillLevel > 0,
                  let idx = targetIndexByTreeID[deco.skillTreeID] else {
                continue
            }
            grouped[idx].append(deco)
        }

        var pruned = Array(repeating: [RiseArmorSetFinderDataset.DecorationRecord](), count: targetCount)
        var gains = Array(repeating: Array(repeating: 0, count: 5), count: targetCount)
        var minSlots = Array(repeating: Int.max, count: targetCount)
        var anyGain = Array(repeating: 0, count: 5)

        for i in 0..<targetCount {
            let list = grouped[i]
            // Keep only non-dominated decorations (smaller-or-equal slot with strictly greater level dominates)
            let kept = list.filter { cand in
                !list.contains { other in
                    other.id != cand.id
                        && other.slot <= cand.slot
                        && other.skillLevel >= cand.skillLevel
                        && (other.slot < cand.slot || other.skillLevel > cand.skillLevel || other.id < cand.id)
                }
            }.sorted { lhs, rhs in
                if lhs.skillLevel != rhs.skillLevel { return lhs.skillLevel > rhs.skillLevel }
                return lhs.slot < rhs.slot
            }
            pruned[i] = kept

            for deco in kept {
                minSlots[i] = min(minSlots[i], deco.slot)
                for tier in deco.slot...4 {
                    gains[i][tier] = max(gains[i][tier], deco.skillLevel)
                    anyGain[tier] = max(anyGain[tier], deco.skillLevel)
                }
            }
        }

        self.decosForSkill = pruned
        self.maxGainByTier = gains
        self.minSlotForSkill = minSlots
        self.maxGainAnySkill = anyGain
    }

    /// Fast necessary condition: can `available` sockets possibly cover `deficits`?
    func canCoverOptimistically(deficits: [Int], available: RiseSlotHistogram) -> Bool {
        var totalDeficit = 0
        var minSocketsNeeded = 0
        var minAtLeast2 = 0
        var minAtLeast3 = 0
        var minAtLeast4 = 0

        for i in 0..<targetCount where deficits[i] > 0 {
            let need = deficits[i]
            let minSlot = minSlotForSkill[i]
            if minSlot == Int.max { return false }

            let g = maxGainByTier[i]
            let maxPossible = available.lv1 * g[1] + available.lv2 * g[2] + available.lv3 * g[3] + available.lv4 * g[4]
            if need > maxPossible { return false }

            let maxSingle = g[4]
            guard maxSingle > 0 else { return false }
            let minCount = (need + maxSingle - 1) / maxSingle
            minSocketsNeeded += minCount
            if minSlot >= 2 { minAtLeast2 += minCount }
            if minSlot >= 3 { minAtLeast3 += minCount }
            if minSlot >= 4 { minAtLeast4 += minCount }
            totalDeficit += need
        }

        if minSocketsNeeded > available.totalSockets { return false }
        if minAtLeast2 > available.countAtLeast(2) { return false }
        if minAtLeast3 > available.countAtLeast(3) { return false }
        if minAtLeast4 > available.countAtLeast(4) { return false }

        let maxAggregate = available.lv1 * maxGainAnySkill[1]
            + available.lv2 * maxGainAnySkill[2]
            + available.lv3 * maxGainAnySkill[3]
            + available.lv4 * maxGainAnySkill[4]
        return totalDeficit <= maxAggregate
    }

    /// Exact tiered-slot decoration solver minimizing wasted socket weight.
    func solve(deficits: [Int], available: RiseSlotHistogram) -> Solution? {
        guard canCoverOptimistically(deficits: deficits, available: available) else { return nil }

        var remDeficits = deficits
        var remSlots = available
        var placed: [RiseArmorSetFinderDataset.DecorationRecord] = []

        func backtrack() -> Bool {
            // Pick the unsatisfied skill with highest minimum slot requirement (hardest first),
            // breaking ties by fewest decoration options.
            var chosenSkill = -1
            var bestMinSlot = -1
            var bestOptions = Int.max
            for i in 0..<targetCount where remDeficits[i] > 0 {
                let options = decosForSkill[i].count
                if options == 0 { return false }
                let minSlot = minSlotForSkill[i]
                if minSlot > bestMinSlot || (minSlot == bestMinSlot && options < bestOptions) {
                    bestMinSlot = minSlot
                    bestOptions = options
                    chosenSkill = i
                }
            }
            if chosenSkill == -1 {
                return true
            }
            if !canCoverOptimistically(deficits: remDeficits, available: remSlots) {
                return false
            }

            let need = remDeficits[chosenSkill]
            // Prefer decorations that cover `need` cleanly without unnecessary overshooting,
            // trying largest-gain first when `need` is large and smallest-slot first when `need` is small.
            let candidates = decosForSkill[chosenSkill].sorted { lhs, rhs in
                let lEff = min(lhs.skillLevel, need)
                let rEff = min(rhs.skillLevel, need)
                if lEff != rEff { return lEff > rEff }
                return lhs.slot < rhs.slot
            }

            for deco in candidates {
                guard let usedTier = smallestAvailableTier(atLeast: deco.slot, in: remSlots) else {
                    continue
                }
                decrementTier(usedTier, in: &remSlots)
                remDeficits[chosenSkill] -= deco.skillLevel
                placed.append(deco)

                if backtrack() {
                    return true
                }

                placed.removeLast()
                remDeficits[chosenSkill] += deco.skillLevel
                incrementTier(usedTier, in: &remSlots)
            }
            return false
        }

        guard backtrack() else { return nil }
        return Solution(decorations: placed, remaining: remSlots)
    }

    private func smallestAvailableTier(atLeast minSlot: Int, in slots: RiseSlotHistogram) -> Int? {
        if minSlot <= 1 && slots.lv1 > 0 { return 1 }
        if minSlot <= 2 && slots.lv2 > 0 { return 2 }
        if minSlot <= 3 && slots.lv3 > 0 { return 3 }
        if minSlot <= 4 && slots.lv4 > 0 { return 4 }
        return nil
    }

    private func decrementTier(_ tier: Int, in slots: inout RiseSlotHistogram) {
        switch tier {
        case 1: slots.lv1 -= 1
        case 2: slots.lv2 -= 1
        case 3: slots.lv3 -= 1
        case 4: slots.lv4 -= 1
        default: break
        }
    }

    private func incrementTier(_ tier: Int, in slots: inout RiseSlotHistogram) {
        switch tier {
        case 1: slots.lv1 += 1
        case 2: slots.lv2 += 1
        case 3: slots.lv3 += 1
        case 4: slots.lv4 += 1
        default: break
        }
    }
}
