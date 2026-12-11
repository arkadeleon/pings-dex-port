//
//  MoveEffectivenessCalculator.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import DexAppKit
import Foundation

/// A defending Pokémon (optionally paired with one of its abilities from `DB_PM_AdvVSType`)
/// evaluated by `MoveEffectivenessEngine`.
struct MoveCoverageTarget: Identifiable, Hashable, Sendable {
    let id: Int
    let pokemonID: Int
    let dexNumber: Int
    let name: String
    let primaryType: PokeType
    let secondaryType: PokeType?
    let abilityID: Int
    let abilityName: String
    /// 18 precomputed ability-adjusted multipliers (`PM_AdvVSType1`…`PM_AdvVSType18`),
    /// indexed by `PokeType.rawValue - 1`.
    let abilityMultipliers: [Double]

    var smallIconName: String {
        String(format: "PM_Small_%04d", pokemonID)
    }

    /// Loads all 2,304 `(Pokémon, Ability)` defensive profiles from `DB_PM_AdvVSType`
    /// joined with `DB_PM_Basic`, `ID_PM_Name`, `ID_PM_Forme`, and `ID_AB_Name`.
    static func loadAll(
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [MoveCoverageTarget] {
        let lang = language.rawValue
        let vsCols = (1...18).map { "c.PM_AdvVSType\($0)" }.joined(separator: ", ")
        let sql = """
            SELECT c.ID AS RowID,
                   a.PM_ID,
                   a.PM_ID_Dex1,
                   a.PM_Forme_ID,
                   b.PM_Name_\(lang) AS PMName,
                   b.PM_Name_0 AS PMNameFallback,
                   f.PM_Forme_\(lang) AS FormeName,
                   f.PM_Forme_0 AS FormeFallback,
                   a.Type1_ID,
                   a.Type2_ID,
                   c.Ability_ID,
                   d.AB_Name_\(lang) AS AbilityName,
                   d.AB_Name_0 AS AbilityFallback,
                   \(vsCols)
            FROM DB_PM_AdvVSType c
            JOIN DB_PM_Basic a ON a.PM_ID = c.PM_ID
            JOIN ID_PM_Name b ON b.PM_ID_Dex1 = a.PM_ID_Dex1
            LEFT JOIN ID_PM_Forme f ON f.PM_Forme_ID = a.PM_Forme_ID
            LEFT JOIN ID_AB_Name d ON d.AB_ID = c.Ability_ID
            WHERE c.PM_ID > 0
            ORDER BY a.PM_ID_Dex1, a.PM_ID, c.ID
            """
        let rows = try await database.rows(sql)
        var result: [MoveCoverageTarget] = []
        result.reserveCapacity(rows.count)

        for row in rows {
            let rowID = try row.int("RowID")
            let pokemonID = try row.int("PM_ID")
            let dexNumber = try row.int("PM_ID_Dex1")
            let formeID = try row.int("PM_Forme_ID")
            let baseName = Self.resolved(
                primary: try row.optionalString("PMName"),
                fallback: try row.optionalString("PMNameFallback") ?? "#\(dexNumber)"
            )
            let forme = formeID > 0 ? Self.resolved(
                primary: try row.optionalString("FormeName"),
                fallback: try row.optionalString("FormeFallback") ?? ""
            ) : ""
            let fullName = forme.isEmpty ? baseName : "\(baseName) (\(forme))"

            let primaryType = PokeType(rawValue: try row.int("Type1_ID")) ?? .normal
            let secondaryRaw = try row.int("Type2_ID")
            let secondaryType = secondaryRaw > 0 ? PokeType(rawValue: secondaryRaw) : nil

            let abilityID = try row.int("Ability_ID")
            let abilityName = Self.resolved(
                primary: try row.optionalString("AbilityName"),
                fallback: try row.optionalString("AbilityFallback") ?? ""
            )

            var multipliers: [Double] = []
            multipliers.reserveCapacity(18)
            for idx in 1...18 {
                multipliers.append(try row.double("PM_AdvVSType\(idx)"))
            }

            result.append(MoveCoverageTarget(
                id: rowID,
                pokemonID: pokemonID,
                dexNumber: dexNumber,
                name: fullName,
                primaryType: primaryType,
                secondaryType: secondaryType,
                abilityID: abilityID,
                abilityName: abilityName,
                abilityMultipliers: multipliers
            ))
        }
        return result
    }

    private static func resolved(primary: String?, fallback: String) -> String {
        if let trimmed = primary?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty {
            return trimmed
        }
        return fallback.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Coarse offensive coverage tier for filtering and summary counts.
enum MoveCoverageTier: Int, CaseIterable, Hashable, Sendable {
    case all = 0
    case superEffective
    case neutral
    case resisted
    case immune

    static func from(multiplier: Double) -> MoveCoverageTier {
        if multiplier >= 1.99 { return .superEffective }
        if multiplier >= 0.99 { return .neutral }
        if multiplier > 0.001 { return .resisted }
        return .immune
    }
}

/// One evaluated defending Pokémon (or Pokémon + Ability) against a chosen set of attacking move types.
struct MoveCoverageEntry: Identifiable, Hashable, Sendable {
    let id: Int
    let target: MoveCoverageTarget
    let bestMultiplier: Double
    let bestAttackingType: PokeType
    let tier: MoveCoverageTier

    var formattedMultiplier: String {
        if abs(bestMultiplier - 4.0) < 0.001 { return "4×" }
        if abs(bestMultiplier - 2.0) < 0.001 { return "2×" }
        if abs(bestMultiplier - 1.0) < 0.001 { return "1×" }
        if abs(bestMultiplier - 0.5) < 0.001 { return "½×" }
        if abs(bestMultiplier - 0.25) < 0.001 { return "¼×" }
        if abs(bestMultiplier) < 0.001 { return "0×" }
        return String(format: "%.2g×", bestMultiplier)
    }
}

/// Aggregate offensive coverage statistics and per-target breakdown.
struct MoveCoverageSummary: Equatable, Sendable {
    let total: Int
    let superEffectiveCount: Int
    let neutralCount: Int
    let resistedCount: Int
    let immuneCount: Int
    let entries: [MoveCoverageEntry]

    static let empty = MoveCoverageSummary(
        total: 0,
        superEffectiveCount: 0,
        neutralCount: 0,
        resistedCount: 0,
        immuneCount: 0,
        entries: []
    )
}

/// Pure `nonisolated` offensive move-coverage evaluator matching `Form_App_MoveEffectCalculator`.
enum MoveEffectivenessEngine {
    static func evaluate(
        moveTypes: [PokeType],
        targets: [MoveCoverageTarget],
        rule: BattleRule,
        includeAbilities: Bool,
        chart: TypeEffectiveness
    ) -> MoveCoverageSummary {
        // Preserve user order while deduplicating move types.
        var uniqueMoves: [PokeType] = []
        for type in moveTypes where !uniqueMoves.contains(type) {
            uniqueMoves.append(type)
        }
        guard !uniqueMoves.isEmpty else { return .empty }

        let useAbilities = includeAbilities && rule == .normal
        let activeTargets: [MoveCoverageTarget]
        if useAbilities {
            activeTargets = targets
        } else {
            // Deduplicate to one row per Pokémon form when abilities are not considered.
            var seen = Set<Int>()
            seen.reserveCapacity(1051)
            activeTargets = targets.filter { seen.insert($0.pokemonID).inserted }
        }

        var entries: [MoveCoverageEntry] = []
        entries.reserveCapacity(activeTargets.count)
        var superCount = 0
        var neutralCount = 0
        var resistedCount = 0
        var immuneCount = 0

        for target in activeTargets {
            var bestMult = -1.0
            var bestType = uniqueMoves[0]

            for moveType in uniqueMoves {
                let mult: Double
                if useAbilities {
                    let index = moveType.rawValue - 1
                    mult = target.abilityMultipliers.indices.contains(index)
                        ? target.abilityMultipliers[index]
                        : chart.multiplier(attacking: moveType, defending: target.primaryType, secondary: target.secondaryType)
                } else {
                    mult = chart.multiplier(
                        attacking: moveType,
                        defending: target.primaryType,
                        secondary: target.secondaryType
                    )
                }
                if mult > bestMult + 0.0001 {
                    bestMult = mult
                    bestType = moveType
                }
            }

            let tier = MoveCoverageTier.from(multiplier: bestMult)
            switch tier {
            case .superEffective: superCount += 1
            case .neutral: neutralCount += 1
            case .resisted: resistedCount += 1
            case .immune: immuneCount += 1
            case .all: break
            }

            entries.append(MoveCoverageEntry(
                id: useAbilities ? target.id : target.pokemonID,
                target: target,
                bestMultiplier: bestMult,
                bestAttackingType: bestType,
                tier: tier
            ))
        }

        return MoveCoverageSummary(
            total: entries.count,
            superEffectiveCount: superCount,
            neutralCount: neutralCount,
            resistedCount: resistedCount,
            immuneCount: immuneCount,
            entries: entries
        )
    }
}
