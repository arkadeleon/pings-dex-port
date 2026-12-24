//
//  IVCalculator.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import DexAppKit
import Foundation

/// Lightweight Pokémon entry with base stats loaded from `DB_PM_Basic` for IV calculation.
struct IVPokemon: Identifiable, Hashable, Sendable {
    let id: Int
    let dexNumber: Int
    let name: String
    let baseStats: BaseStats

    var smallIconName: String {
        String(format: "PM_Small_%04d", id)
    }

    static func loadAll(
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [IVPokemon] {
        let lang = language.rawValue
        let sql = """
            SELECT a.PM_ID,
                   a.PM_ID_Dex1,
                   a.PM_Forme_ID,
                   b.PM_Name_\(lang) AS PMName,
                   b.PM_Name_0 AS PMNameFallback,
                   f.PM_Forme_\(lang) AS FormeName,
                   f.PM_Forme_0 AS FormeFallback,
                   a.BS_HP, a.BS_ATK, a.BS_DEF, a.BS_SPATK, a.BS_SPDEF, a.BS_SPD
            FROM DB_PM_Basic a
            JOIN ID_PM_Name b ON b.PM_ID_Dex1 = a.PM_ID_Dex1
            LEFT JOIN ID_PM_Forme f ON f.PM_Forme_ID = a.PM_Forme_ID
            ORDER BY a.PM_ID_Dex1, a.PM_ID
            """
        let rows = try await database.rows(sql)
        var result: [IVPokemon] = []
        result.reserveCapacity(rows.count)

        for row in rows {
            let id = try row.int("PM_ID")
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

            let stats = BaseStats(
                hp: try row.int("BS_HP"),
                attack: try row.int("BS_ATK"),
                defense: try row.int("BS_DEF"),
                spAttack: try row.int("BS_SPATK"),
                spDefense: try row.int("BS_SPDEF"),
                speed: try row.int("BS_SPD")
            )
            result.append(IVPokemon(id: id, dexNumber: dexNumber, name: fullName, baseStats: stats))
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

/// One level observation (observed stats + EVs at a given Level) used to narrow possible IVs.
struct IVObservation: Equatable, Hashable, Sendable {
    var level: Int
    var stats: [PokeStat : Int]
    var evs: [PokeStat : Int]

    init(level: Int, stats: [PokeStat : Int], evs: [PokeStat : Int] = [:]) {
        self.level = level
        self.stats = stats
        self.evs = evs
    }
}

/// Narrowed possible IV set (`0...31`) for a single stat.
struct IVStatResult: Equatable, Hashable, Sendable {
    let stat: PokeStat
    let possibleIVs: [Int]

    var isPossible: Bool { !possibleIVs.isEmpty }
    var minIV: Int? { possibleIVs.first }
    var maxIV: Int? { possibleIVs.last }

    var formattedRange: String {
        guard let first = possibleIVs.first, let last = possibleIVs.last else {
            return String(localized: "Invalid")
        }
        if first == last { return "\(first)" }
        return "\(first)–\(last)"
    }
}

/// Complete IV calculation result across all 6 stats plus possible Hidden Power types.
struct IVCalculationResult: Equatable, Sendable {
    let statResults: [PokeStat : IVStatResult]
    let hiddenPowerTypes: [PokeType]

    var isCompletelyValid: Bool {
        PokeStat.allCases.allSatisfy { statResults[$0]?.isPossible == true }
    }
}

/// Pure `nonisolated` Gen 3–7 stat, IV-bound narrowing, and Hidden Power engine.
enum IVCalculatorEngine {
    /// The 16 possible Hidden Power types in exact Gen 3–7 index order (`0...15`).
    static let hiddenPowerOrder: [PokeType] = [
        .fighting, .flying, .poison, .ground,
        .rock, .bug, .ghost, .steel,
        .fire, .water, .grass, .electric,
        .psychic, .ice, .dragon, .dark,
    ]

    /// Computes a single stat value at `level` for a given `base`, `iv`, `ev`, and `natureMultiplier`.
    /// Handles Shedinja (`stat == .hp && base == 1`) returning `1`.
    static func statValue(
        stat: PokeStat,
        base: Int,
        level: Int,
        iv: Int,
        ev: Int,
        natureMultiplier: Double = 1.0
    ) -> Int {
        let lv = max(1, min(level, 100))
        let clampedIV = max(0, min(iv, 31))
        let clampedEV = max(0, min(ev, 252))

        if stat == .hp {
            if base == 1 { return 1 } // Shedinja always has 1 HP
            return ((2 * base + clampedIV + (clampedEV / 4)) * lv) / 100 + lv + 10
        } else {
            let core = ((2 * base + clampedIV + (clampedEV / 4)) * lv) / 100 + 5
            return Int(floor(Double(core) * natureMultiplier))
        }
    }

    /// Solves possible IVs (`0...31`) per stat by intersecting all `observations`, and derives
    /// the exact set of possible Hidden Power types.
    static func solve(
        baseStats: BaseStats,
        nature: Nature?,
        observations: [IVObservation]
    ) -> IVCalculationResult {
        var results: [PokeStat : IVStatResult] = [:]

        for stat in PokeStat.allCases {
            let base = baseStats[stat]
            let multiplier = nature?.multiplier(for: stat) ?? 1.0
            var candidates = Array(0...31)

            for obs in observations {
                guard let observed = obs.stats[stat] else { continue }
                let ev = obs.evs[stat] ?? 0
                candidates = candidates.filter { iv in
                    statValue(
                        stat: stat,
                        base: base,
                        level: obs.level,
                        iv: iv,
                        ev: ev,
                        natureMultiplier: multiplier
                    ) == observed
                }
            }
            results[stat] = IVStatResult(stat: stat, possibleIVs: candidates)
        }

        let hpTypes = possibleHiddenPowerTypes(from: results)
        return IVCalculationResult(statResults: results, hiddenPowerTypes: hpTypes)
    }

    /// Computes the exact Hidden Power type for a concrete 6-IV tuple.
    static func hiddenPowerType(hp: Int, atk: Int, def: Int, spAtk: Int, spDef: Int, spd: Int) -> PokeType {
        let bits =
            (hp & 1)
            + 2 * (atk & 1)
            + 4 * (def & 1)
            + 8 * (spd & 1)
            + 16 * (spAtk & 1)
            + 32 * (spDef & 1)
        let index = (bits * 15) / 63
        return hiddenPowerOrder[index]
    }

    /// Derives all possible Hidden Power types from narrowed IV parity sets (`O(2^6) = 64` max).
    private static func possibleHiddenPowerTypes(from results: [PokeStat : IVStatResult]) -> [PokeType] {
        func parities(for stat: PokeStat) -> [Int] {
            guard let ivs = results[stat]?.possibleIVs, !ivs.isEmpty else { return [] }
            let hasEven = ivs.contains { $0 % 2 == 0 }
            let hasOdd = ivs.contains { $0 % 2 == 1 }
            var out: [Int] = []
            if hasEven { out.append(0) }
            if hasOdd { out.append(1) }
            return out
        }

        let hpP = parities(for: .hp)
        let atkP = parities(for: .attack)
        let defP = parities(for: .defense)
        let spAtkP = parities(for: .spAttack)
        let spDefP = parities(for: .spDefense)
        let spdP = parities(for: .speed)

        guard !hpP.isEmpty, !atkP.isEmpty, !defP.isEmpty, !spAtkP.isEmpty, !spDefP.isEmpty, !spdP.isEmpty else {
            return []
        }

        var seen = Set<PokeType>()
        for hp in hpP {
            for atk in atkP {
                for def in defP {
                    for spd in spdP {
                        for spAtk in spAtkP {
                            for spDef in spDefP {
                                seen.insert(hiddenPowerType(
                                    hp: hp, atk: atk, def: def, spAtk: spAtk, spDef: spDef, spd: spd
                                ))
                            }
                        }
                    }
                }
            }
        }
        return hiddenPowerOrder.filter { seen.contains($0) }
    }
}
