//
//  BreedingChainCalculator.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import DexAppKit
import Foundation

/// Lightweight Pokémon breeding profile loaded from `DB_PM_Basic`.
struct BreedingPokemon: Identifiable, Hashable, Sendable {
    static let dittoEggGroupID = 13
    static let undiscoveredEggGroupID = 15
    static let femaleOnlyGenderID = 1
    static let maleOnlyGenderID = 7
    static let genderlessID = 8

    let id: Int
    let dexNumber: Int
    let name: String
    let formeID: Int
    let eggGroup1ID: Int
    let eggGroup2ID: Int
    let eggGroup1Name: String
    let eggGroup2Name: String
    let genderRatioID: Int

    var smallIconName: String {
        String(format: "PM_Small_%04d", id)
    }

    /// Mega evolutions (`formeID` 96–98) cannot be used directly as breeding parents.
    var isMega: Bool {
        (96...98).contains(formeID)
    }

    /// Non-Ditto, non-Undiscovered egg groups (`1...12, 14`).
    var breedableEggGroups: [Int] {
        var groups: [Int] = []
        for g in [eggGroup1ID, eggGroup2ID] where g > 0 && g != Self.dittoEggGroupID && g != Self.undiscoveredEggGroupID {
            if !groups.contains(g) {
                groups.append(g)
            }
        }
        return groups
    }

    var eggGroupsSummary: String {
        var parts: [String] = []
        if eggGroup1ID > 0 && !eggGroup1Name.isEmpty { parts.append(eggGroup1Name) }
        if eggGroup2ID > 0 && eggGroup2ID != eggGroup1ID && !eggGroup2Name.isEmpty { parts.append(eggGroup2Name) }
        return parts.joined(separator: " / ")
    }

    /// Can act as a male parent (father) passing Egg Moves.
    var canBeFather: Bool {
        !isMega
            && genderRatioID != Self.femaleOnlyGenderID
            && genderRatioID != Self.genderlessID
            && !breedableEggGroups.isEmpty
    }

    /// Can act as an intermediate bridge (must be able to be both female to receive and male to pass on).
    var canBeBridge: Bool {
        canBeFather && genderRatioID != Self.maleOnlyGenderID
    }

    func sharesEggGroup(with other: BreedingPokemon) -> Bool {
        for g in breedableEggGroups where other.breedableEggGroups.contains(g) {
            return true
        }
        return false
    }
}

/// An Egg Move selectable for a target Pokémon in the active `GameVersion`.
struct BreedingMoveOption: Identifiable, Hashable, Sendable {
    var id: Int { moveID }
    let moveID: Int
    let name: String
    let type: PokeType
}

/// One Pokémon + learn method step along a breeding chain.
struct BreedingChainStep: Equatable, Hashable, Sendable {
    let pokemon: BreedingPokemon
    let learnMethod: String
    let isEggMove: Bool
}

/// A complete valid breeding chain from an initial non-Egg-move father to the target Pokémon.
struct BreedingChain: Identifiable, Hashable, Sendable {
    let id: Int
    let moveID: Int
    let moveName: String
    let moveType: PokeType
    /// Ordered from initial father (`steps.first`) through any bridges to target (`steps.last`).
    let steps: [BreedingChainStep]
    /// `true` when this single direct father can pass all selected moves simultaneously.
    let isCombinedAllMoves: Bool

    /// Number of breeding hops (`1` = Direct Parent, `2` = 2-Step Chain, etc.).
    var hopCount: Int {
        max(1, steps.count - 1)
    }

    var initialFather: BreedingPokemon {
        steps[0].pokemon
    }

    var initialLearnMethod: String {
        steps[0].learnMethod
    }

    var chainDescription: String {
        steps.map { "\($0.pokemon.name) (\($0.learnMethod))" }.joined(separator: " → ")
    }
}

/// One raw learner record from `DB_PM_MV<version>` for a move.
struct BreedingMoveLearner: Hashable, Sendable {
    let pokemonID: Int
    let lvID: Int
    let methodName: String

    var isEggMove: Bool { lvID == 301 }
}

/// Database queries for the Breeding Chain Calculator.
enum BreedingChainData {
    static let eggMoveLVID = 301

    /// Loads all Pokémon breeding profiles from `DB_PM_Basic`.
    static func loadAllPokemon(
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [BreedingPokemon] {
        let lang = language.rawValue
        let sql = """
            SELECT a.PM_ID,
                   a.PM_ID_Dex1,
                   a.PM_Forme_ID,
                   b.PM_Name_\(lang) AS PMName,
                   b.PM_Name_0 AS PMNameFallback,
                   f.PM_Forme_\(lang) AS FormeName,
                   f.PM_Forme_0 AS FormeFallback,
                   a.PM_EggGroup1_ID,
                   a.PM_EggGroup2_ID,
                   eg1.PM_EggGroup_\(lang) AS Egg1Name,
                   eg1.PM_EggGroup_0 AS Egg1Fallback,
                   eg2.PM_EggGroup_\(lang) AS Egg2Name,
                   eg2.PM_EggGroup_0 AS Egg2Fallback,
                   a.PM_GenderRatio_ID
            FROM DB_PM_Basic a
            JOIN ID_PM_Name b ON b.PM_ID_Dex1 = a.PM_ID_Dex1
            LEFT JOIN ID_PM_Forme f ON f.PM_Forme_ID = a.PM_Forme_ID
            LEFT JOIN ID_PM_EggGroup eg1 ON eg1.PM_EggGroup_ID = a.PM_EggGroup1_ID
            LEFT JOIN ID_PM_EggGroup eg2 ON eg2.PM_EggGroup_ID = a.PM_EggGroup2_ID
            ORDER BY a.PM_ID_Dex1, a.PM_ID
            """
        let rows = try await database.rows(sql)
        var result: [BreedingPokemon] = []
        result.reserveCapacity(rows.count)

        for row in rows {
            let id = try row.int("PM_ID")
            let dexNumber = try row.int("PM_ID_Dex1")
            let formeID = try row.int("PM_Forme_ID")
            let baseName = Self.resolved(try row.optionalString("PMName"), fallback: try row.optionalString("PMNameFallback") ?? "#\(dexNumber)")
            let forme = formeID > 0 ? Self.resolved(try row.optionalString("FormeName"), fallback: try row.optionalString("FormeFallback") ?? "") : ""
            let fullName = forme.isEmpty ? baseName : "\(baseName) (\(forme))"

            result.append(BreedingPokemon(
                id: id,
                dexNumber: dexNumber,
                name: fullName,
                formeID: formeID,
                eggGroup1ID: try row.int("PM_EggGroup1_ID"),
                eggGroup2ID: try row.int("PM_EggGroup2_ID"),
                eggGroup1Name: Self.resolved(try row.optionalString("Egg1Name"), fallback: try row.optionalString("Egg1Fallback") ?? ""),
                eggGroup2Name: Self.resolved(try row.optionalString("Egg2Name"), fallback: try row.optionalString("Egg2Fallback") ?? ""),
                genderRatioID: try row.int("PM_GenderRatio_ID")
            ))
        }
        return result
    }

    /// Returns the set of `PM_ID`s that have at least one Egg Move (`LV_ID = 301`) in `version`.
    static func loadPokemonIDsWithEggMoves(
        version: GameVersion,
        in database: Database
    ) async throws(DatabaseError) -> Set<Int> {
        let sql = "SELECT DISTINCT PM_ID FROM \(version.learnsetTableName) WHERE LV_ID = \(eggMoveLVID)"
        let rows = try await database.rows(sql)
        var ids = Set<Int>()
        ids.reserveCapacity(rows.count)
        for row in rows {
            ids.insert(try row.int("PM_ID"))
        }
        return ids
    }

    /// Loads all Egg Moves (`LV_ID = 301`) learnable by `pokemonID` in `version`.
    static func loadEggMoves(
        forPokemonID pokemonID: Int,
        version: GameVersion,
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [BreedingMoveOption] {
        let lang = language.rawValue
        let sql = """
            SELECT DISTINCT mv.MV_ID,
                   nm.MV_Name_\(lang) AS MoveName,
                   nm.MV_Name_0 AS MoveFallback,
                   mb.Type_ID
            FROM \(version.learnsetTableName) mv
            JOIN DB_MV_Basic mb ON mb.MV_ID = mv.MV_ID
            JOIN ID_MV_Name nm ON nm.MV_ID = mv.MV_ID
            WHERE mv.PM_ID = ? AND mv.LV_ID = \(eggMoveLVID)
            ORDER BY MoveName
            """
        let rows = try await database.rows(sql, [.integer(Int64(pokemonID))])
        var result: [BreedingMoveOption] = []
        result.reserveCapacity(rows.count)
        for row in rows {
            let moveID = try row.int("MV_ID")
            let name = Self.resolved(try row.optionalString("MoveName"), fallback: try row.optionalString("MoveFallback") ?? "#\(moveID)")
            let type = PokeType(rawValue: try row.int("Type_ID")) ?? .normal
            result.append(BreedingMoveOption(moveID: moveID, name: name, type: type))
        }
        return result
    }

    /// Loads all learners of `moveIDs` in `version`, grouped by `moveID`.
    static func loadLearners(
        forMoveIDs moveIDs: [Int],
        version: GameVersion,
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [Int : [BreedingMoveLearner]] {
        let uniqueIDs = Array(Set(moveIDs)).sorted()
        guard !uniqueIDs.isEmpty else { return [:] }
        let lang = language.rawValue
        let idList = uniqueIDs.map(String.init).joined(separator: ",")
        let sql = """
            SELECT mv.MV_ID,
                   mv.PM_ID,
                   mv.LV_ID,
                   lv.LV_Name_\(lang) AS MethodName,
                   lv.LV_Name_0 AS MethodFallback
            FROM \(version.learnsetTableName) mv
            LEFT JOIN ID_LV_Name lv ON lv.LV_ID = mv.LV_ID
            WHERE mv.MV_ID IN (\(idList))
            ORDER BY mv.MV_ID, mv.PM_ID, mv.LV_ID
            """
        let rows = try await database.rows(sql)
        var grouped: [Int : [BreedingMoveLearner]] = [:]
        for row in rows {
            let moveID = try row.int("MV_ID")
            let pokemonID = try row.int("PM_ID")
            let lvID = try row.int("LV_ID")
            let method: String
            if lvID == 0 {
                method = String(localized: "Evolution", table: "Dex")
            } else if (1...100).contains(lvID) {
                method = "Lv.\(lvID)"
            } else {
                let fallback = try row.optionalString("MethodFallback") ?? "Lv.\(lvID)"
                method = Self.resolved(try row.optionalString("MethodName"), fallback: fallback)
            }
            grouped[moveID, default: []].append(BreedingMoveLearner(
                pokemonID: pokemonID,
                lvID: lvID,
                methodName: method
            ))
        }
        return grouped
    }

    private static func resolved(_ primary: String?, fallback: String) -> String {
        if let trimmed = primary?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty {
            return trimmed
        }
        return fallback.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Pure `nonisolated` BFS breeding-chain graph solver.
enum BreedingChainEngine {
    /// Finds shortest valid breeding chains from non-Egg-move fathers to `target` for each selected move,
    /// plus combined direct fathers when 2–4 moves are selected simultaneously.
    static func findChains(
        target: BreedingPokemon,
        selectedMoves: [BreedingMoveOption],
        allPokemon: [BreedingPokemon],
        learnersByMove: [Int : [BreedingMoveLearner]],
        maxDepth: Int = 3,
        maxChainsPerMove: Int = 50
    ) -> [BreedingChain] {
        guard !selectedMoves.isEmpty, !target.breedableEggGroups.isEmpty else { return [] }

        let pokemonByID = Dictionary(uniqueKeysWithValues: allPokemon.map { ($0.id, $0) })
        let eggLabel = String(localized: "Egg")

        // Build Egg Group -> breedable fathers adjacency map for fast BFS.
        var fathersByEggGroup: [Int : [BreedingPokemon]] = [:]
        for mon in allPokemon where mon.canBeFather {
            for group in mon.breedableEggGroups {
                fathersByEggGroup[group, default: []].append(mon)
            }
        }

        var results: [BreedingChain] = []
        var nextID = 1

        // 1. If 2+ moves are selected, find direct non-Egg fathers that can pass ALL selected moves simultaneously.
        if selectedMoves.count > 1 {
            var directLearnersPerMove: [Int : [Int: String]] = [:]
            for move in selectedMoves {
                var map: [Int : String] = [:]
                for learner in learnersByMove[move.moveID] ?? [] where !learner.isEggMove {
                    guard let mon = pokemonByID[learner.pokemonID],
                          mon.canBeFather,
                          mon.dexNumber != target.dexNumber,
                          mon.sharesEggGroup(with: target) else { continue }
                    if map[mon.id] == nil {
                        map[mon.id] = learner.methodName
                    }
                }
                directLearnersPerMove[move.moveID] = map
            }

            let commonFatherIDs = selectedMoves.reduce(into: Set<Int>()) { acc, move in
                let ids = Set((directLearnersPerMove[move.moveID] ?? [:]).keys)
                if acc.isEmpty && move.moveID == selectedMoves[0].moveID {
                    acc = ids
                } else {
                    acc.formIntersection(ids)
                }
            }

            let combinedLabel = selectedMoves.map(\.name).joined(separator: " + ")
            let sortedCommon = commonFatherIDs
                .compactMap { pokemonByID[$0] }
                .sorted { ($0.dexNumber, $0.id) < ($1.dexNumber, $1.id) }

            for father in sortedCommon {
                let methods = selectedMoves
                    .compactMap { directLearnersPerMove[$0.moveID]?[father.id] }
                    .joined(separator: " / ")
                let steps = [
                    BreedingChainStep(pokemon: father, learnMethod: methods, isEggMove: false),
                    BreedingChainStep(pokemon: target, learnMethod: eggLabel, isEggMove: true),
                ]
                results.append(BreedingChain(
                    id: nextID,
                    moveID: selectedMoves[0].moveID,
                    moveName: combinedLabel,
                    moveType: selectedMoves[0].type,
                    steps: steps,
                    isCombinedAllMoves: true
                ))
                nextID += 1
            }
        }

        // 2. Per-move shortest-path BFS (Direct -> 2-step -> 3-step).
        for move in selectedMoves {
            let learners = learnersByMove[move.moveID] ?? []
            var nonEggMethodByPM: [Int : String] = [:]
            var eggLearnerIDs = Set<Int>()

            for learner in learners {
                if learner.isEggMove {
                    eggLearnerIDs.insert(learner.pokemonID)
                } else if nonEggMethodByPM[learner.pokemonID] == nil {
                    nonEggMethodByPM[learner.pokemonID] = learner.methodName
                }
            }

            var moveChains: [BreedingChain] = []
            var seenInitialDex = Set<Int>()

            // Reverse BFS from target: queue holds chains reversed (target -> bridge -> ...).
            var frontier: [[BreedingPokemon]] = [[target]]
            var visitedBridgeDex: Set<Int> = [target.dexNumber]

            for depth in 1...max(1, maxDepth) {
                var nextFrontier: [[BreedingPokemon]] = []
                var levelBridgeDex = Set<Int>()

                for pathFromTarget in frontier {
                    let currentChild = pathFromTarget.last!
                    var candidateFathers: [BreedingPokemon] = []
                    var seenCand = Set<Int>()

                    for group in currentChild.breedableEggGroups {
                        for father in fathersByEggGroup[group] ?? [] {
                            if seenCand.insert(father.id).inserted {
                                candidateFathers.append(father)
                            }
                        }
                    }

                    for father in candidateFathers {
                        if father.dexNumber == target.dexNumber { continue }
                        if pathFromTarget.contains(where: { $0.dexNumber == father.dexNumber }) { continue }

                        // Terminal match: father learns the move directly (non-egg)!
                        if let method = nonEggMethodByPM[father.id] {
                            guard seenInitialDex.insert(father.dexNumber).inserted else { continue }
                            var forwardSteps: [BreedingChainStep] = [
                                BreedingChainStep(pokemon: father, learnMethod: method, isEggMove: false)
                            ]
                            for node in pathFromTarget.reversed() {
                                forwardSteps.append(BreedingChainStep(
                                    pokemon: node,
                                    learnMethod: eggLabel,
                                    isEggMove: true
                                ))
                            }
                            moveChains.append(BreedingChain(
                                id: nextID,
                                moveID: move.moveID,
                                moveName: move.name,
                                moveType: move.type,
                                steps: forwardSteps,
                                isCombinedAllMoves: false
                            ))
                            nextID += 1
                            if moveChains.count >= maxChainsPerMove { break }
                        } else if depth < maxDepth,
                                  father.canBeBridge,
                                  eggLearnerIDs.contains(father.id),
                                  !visitedBridgeDex.contains(father.dexNumber) {
                            levelBridgeDex.insert(father.dexNumber)
                            nextFrontier.append(pathFromTarget + [father])
                        }
                    }
                    if moveChains.count >= maxChainsPerMove { break }
                }

                visitedBridgeDex.formUnion(levelBridgeDex)
                frontier = nextFrontier
                if moveChains.count >= maxChainsPerMove || frontier.isEmpty { break }
            }

            results.append(contentsOf: moveChains)
        }

        return results
    }
}
