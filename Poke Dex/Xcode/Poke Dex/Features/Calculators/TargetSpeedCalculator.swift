//
//  TargetSpeedCalculator.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import DexAppKit
import Foundation

/// Nature speed modifier (`−10%`, `Neutral`, or `+10%`).
enum SpeedNatureModifier: Int, CaseIterable, Hashable, Codable, Sendable {
    case hindering = -1
    case neutral = 0
    case boosting = 1

    var multiplier: Double {
        switch self {
        case .hindering: 0.9
        case .neutral: 1.0
        case .boosting: 1.1
        }
    }

    var title: String {
        switch self {
        case .hindering: String(localized: "Hindering (−10%)")
        case .neutral: String(localized: "Neutral")
        case .boosting: String(localized: "Boosting (+10%)")
        }
    }
}

/// Held items that modify effective Speed in battle.
enum SpeedItem: Int, CaseIterable, Hashable, Codable, Sendable {
    case none = 0
    case choiceScarf
    case quickPowder
    case ironBall

    var multiplier: Double {
        switch self {
        case .none: 1.0
        case .choiceScarf: 1.5
        case .quickPowder: 2.0
        case .ironBall: 0.5
        }
    }

    var title: String {
        switch self {
        case .none: String(localized: "None")
        case .choiceScarf: String(localized: "Choice Scarf (×1.5)")
        case .quickPowder: String(localized: "Quick Powder (×2)")
        case .ironBall: String(localized: "Iron Ball / Power Item (×0.5)")
        }
    }
}

/// Abilities that modify effective Speed in battle.
enum SpeedAbility: Int, CaseIterable, Hashable, Codable, Sendable {
    case none = 0
    case doubled
    case quickFeet
    case slowStart

    var multiplier: Double {
        switch self {
        case .none: 1.0
        case .doubled: 2.0
        case .quickFeet: 1.5
        case .slowStart: 0.5
        }
    }

    var ignoresParalysisDrop: Bool {
        self == .quickFeet
    }

    var title: String {
        switch self {
        case .none: String(localized: "None")
        case .doubled: String(localized: "Swift Swim / Chlorophyll / Unburden (×2)")
        case .quickFeet: String(localized: "Quick Feet (×1.5)")
        case .slowStart: String(localized: "Slow Start (×0.5)")
        }
    }
}

/// Complete battle Speed build parameters for a Pokémon.
struct SpeedBuild: Equatable, Hashable, Sendable {
    var baseSpeed: Int
    var level: Int = 50
    var iv: Int = 31
    var ev: Int = 252
    var nature: SpeedNatureModifier = .boosting
    /// Stat stage from `-6` to `+6`.
    var stage: Int = 0
    var item: SpeedItem = .none
    var ability: SpeedAbility = .none
    var tailwind: Bool = false
    var paralyzed: Bool = false
}

/// Lightweight Pokémon entry loaded from `DB_PM_Basic` for Speed comparisons.
struct SpeedPokemon: Identifiable, Hashable, Sendable {
    let id: Int
    let dexNumber: Int
    let name: String
    let primaryType: PokeType
    let secondaryType: PokeType?
    let baseSpeed: Int

    var smallIconName: String {
        String(format: "PM_Small_%04d", id)
    }

    static func loadAll(
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [SpeedPokemon] {
        let lang = language.rawValue
        let sql = """
            SELECT a.PM_ID,
                   a.PM_ID_Dex1,
                   a.PM_Forme_ID,
                   b.PM_Name_\(lang) AS PMName,
                   b.PM_Name_0 AS PMNameFallback,
                   f.PM_Forme_\(lang) AS FormeName,
                   f.PM_Forme_0 AS FormeFallback,
                   a.Type1_ID,
                   a.Type2_ID,
                   a.BS_SPD
            FROM DB_PM_Basic a
            JOIN ID_PM_Name b ON b.PM_ID_Dex1 = a.PM_ID_Dex1
            LEFT JOIN ID_PM_Forme f ON f.PM_Forme_ID = a.PM_Forme_ID
            ORDER BY a.PM_ID_Dex1, a.PM_ID
            """
        let rows = try await database.rows(sql)
        var result: [SpeedPokemon] = []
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
            let primaryType = PokeType(rawValue: try row.int("Type1_ID")) ?? .normal
            let secondaryRaw = try row.int("Type2_ID")
            let secondaryType = secondaryRaw > 0 ? PokeType(rawValue: secondaryRaw) : nil

            result.append(SpeedPokemon(
                id: id,
                dexNumber: dexNumber,
                name: fullName,
                primaryType: primaryType,
                secondaryType: secondaryType,
                baseSpeed: try row.int("BS_SPD")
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

/// Turn-order outcome of an opponent relative to the user's target Speed.
enum SpeedComparisonOutcome: Int, CaseIterable, Hashable, Sendable {
    case movesFirst = 0
    case tie
    case movesAfter

    var title: String {
        switch self {
        case .movesFirst: String(localized: "Moves First")
        case .tie: String(localized: "Speed Tie")
        case .movesAfter: String(localized: "Moves After")
        }
    }
}

/// One row in the Target Speed comparison table.
struct SpeedComparisonRow: Identifiable, Hashable, Sendable {
    let id: Int
    let pokemon: SpeedPokemon
    let opponentSpeed: Int
    /// `opponentSpeed - targetSpeed` (positive means numerically faster).
    let difference: Int
    let outcome: SpeedComparisonOutcome
}

/// Pure `nonisolated` Gen 3–7 Speed stat and turn-order comparison engine.
enum SpeedCalculatorEngine {
    /// Computes the raw (unboosted) Speed stat before in-battle modifiers.
    static func rawSpeed(base: Int, level: Int, iv: Int, ev: Int, nature: SpeedNatureModifier) -> Int {
        let clampedBase = max(1, min(base, 255))
        let clampedLevel = max(1, min(level, 100))
        let clampedIV = max(0, min(iv, 31))
        let clampedEV = max(0, min(ev, 252))

        let core = ((2 * clampedBase + clampedIV + (clampedEV / 4)) * clampedLevel) / 100 + 5
        return Int(floor(Double(core) * nature.multiplier))
    }

    /// Computes effective in-battle Speed after stat stage, item, ability, Tailwind, and Paralysis.
    static func effectiveSpeed(for build: SpeedBuild) -> Int {
        var speed = rawSpeed(
            base: build.baseSpeed,
            level: build.level,
            iv: build.iv,
            ev: build.ev,
            nature: build.nature
        )

        let stage = max(-6, min(build.stage, 6))
        if stage > 0 {
            speed = (speed * (2 + stage)) / 2
        } else if stage < 0 {
            speed = (speed * 2) / (2 - stage)
        }

        if build.item != .none {
            speed = Int(floor(Double(speed) * build.item.multiplier))
        }
        if build.ability != .none {
            speed = Int(floor(Double(speed) * build.ability.multiplier))
        }
        if build.tailwind {
            speed *= 2
        }
        if build.paralyzed && !build.ability.ignoresParalysisDrop {
            speed = speed / 2
        }
        return max(1, speed)
    }

    /// Compares all `pokemon` (configured with `opponentTemplate` except `baseSpeed`) against `targetSpeed`.
    static func compare(
        targetSpeed: Int,
        pokemon: [SpeedPokemon],
        opponentTemplate: SpeedBuild,
        trickRoom: Bool
    ) -> [SpeedComparisonRow] {
        var rows: [SpeedComparisonRow] = []
        rows.reserveCapacity(pokemon.count)

        for entry in pokemon {
            var opp = opponentTemplate
            opp.baseSpeed = entry.baseSpeed
            let oppSpeed = effectiveSpeed(for: opp)
            let diff = oppSpeed - targetSpeed
            let outcome: SpeedComparisonOutcome
            if oppSpeed == targetSpeed {
                outcome = .tie
            } else if trickRoom {
                outcome = oppSpeed < targetSpeed ? .movesFirst : .movesAfter
            } else {
                outcome = oppSpeed > targetSpeed ? .movesFirst : .movesAfter
            }
            rows.append(SpeedComparisonRow(
                id: entry.id,
                pokemon: entry,
                opponentSpeed: oppSpeed,
                difference: diff,
                outcome: outcome
            ))
        }
        return rows
    }

    /// Returns the smallest `baseSpeed` (`1...255`) whose effective Speed under `opponentTemplate`
    /// is at least `targetSpeed` (or `nil` if even Base 255 cannot reach it).
    static func minimumBaseSpeed(toReach targetSpeed: Int, with opponentTemplate: SpeedBuild) -> Int? {
        for base in 1...255 {
            var candidate = opponentTemplate
            candidate.baseSpeed = base
            if effectiveSpeed(for: candidate) >= targetSpeed {
                return base
            }
        }
        return nil
    }
}
