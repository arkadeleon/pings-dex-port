//
//  CatchRateCalculator.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import DexAppKit
import Foundation

/// All 27 Poké Balls matching `PokeBall_01`…`PokeBall_27` and `DB_IT_Basic` (`IT_Bag_ID = 3`).
enum PokeBallKind: Int, CaseIterable, Hashable, Codable, Sendable {
    case master = 1
    case ultra = 2
    case great = 3
    case poke = 4
    case safari = 5
    case net = 6
    case dive = 7
    case nest = 8
    case repeatBall = 9
    case timer = 10
    case luxury = 11
    case premier = 12
    case dusk = 13
    case heal = 14
    case quick = 15
    case cherish = 16
    case fast = 17
    case level = 18
    case lure = 19
    case heavy = 20
    case love = 21
    case friend = 22
    case moon = 23
    case sport = 24
    case park = 25
    case dream = 26
    case beast = 27

    /// Matching `IT_ID` in `DB_IT_Basic` / `ID_IT_Name`.
    var itemID: Int {
        switch self {
        case .master: 1
        case .ultra: 2
        case .great: 3
        case .poke: 4
        case .safari: 5
        case .net: 6
        case .dive: 7
        case .nest: 8
        case .repeatBall: 9
        case .timer: 10
        case .luxury: 11
        case .premier: 12
        case .dusk: 13
        case .heal: 14
        case .quick: 15
        case .cherish: 16
        case .fast: 492
        case .level: 493
        case .lure: 494
        case .heavy: 495
        case .love: 496
        case .friend: 497
        case .moon: 498
        case .sport: 499
        case .park: 500
        case .dream: 576
        case .beast: 851
        }
    }

    var iconName: String {
        String(format: "PokeBall_%02d", rawValue)
    }

    var englishName: String {
        switch self {
        case .master: "Master Ball"
        case .ultra: "Ultra Ball"
        case .great: "Great Ball"
        case .poke: "Poké Ball"
        case .safari: "Safari Ball"
        case .net: "Net Ball"
        case .dive: "Dive Ball"
        case .nest: "Nest Ball"
        case .repeatBall: "Repeat Ball"
        case .timer: "Timer Ball"
        case .luxury: "Luxury Ball"
        case .premier: "Premier Ball"
        case .dusk: "Dusk Ball"
        case .heal: "Heal Ball"
        case .quick: "Quick Ball"
        case .cherish: "Cherish Ball"
        case .fast: "Fast Ball"
        case .level: "Level Ball"
        case .lure: "Lure Ball"
        case .heavy: "Heavy Ball"
        case .love: "Love Ball"
        case .friend: "Friend Ball"
        case .moon: "Moon Ball"
        case .sport: "Sport Ball"
        case .park: "Park Ball"
        case .dream: "Dream Ball"
        case .beast: "Beast Ball"
        }
    }

    var isGuaranteed: Bool {
        self == .master || self == .park
    }

    /// Loads localized names for all 27 Poké Balls from `ID_IT_Name`.
    static func localizedNames(
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [PokeBallKind : String] {
        let lang = language.rawValue
        let ids = allCases.map { String($0.itemID) }.joined(separator: ",")
        let sql = "SELECT IT_ID, IT_Name_\(lang) AS Name, IT_Name_0 AS Fallback FROM ID_IT_Name WHERE IT_ID IN (\(ids))"
        let rows = try await database.rows(sql)
        var byItemID: [Int : String] = [:]
        for row in rows {
            let itemID = try row.int("IT_ID")
            let primary = try row.optionalString("Name")?.trimmingCharacters(in: .whitespacesAndNewlines)
            let fallback = try row.optionalString("Fallback")?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            byItemID[itemID] = (primary?.isEmpty == false) ? primary! : fallback
        }
        var result: [PokeBallKind : String] = [:]
        for ball in allCases {
            result[ball] = byItemID[ball.itemID] ?? ball.englishName
        }
        return result
    }
}

/// Target Pokémon attributes relevant to Catch Rate calculation.
struct CatchRatePokemon: Identifiable, Hashable, Sendable {
    let id: Int
    let dexNumber: Int
    let name: String
    let catchRate: Int
    /// Metric weight in kilograms (`PM_Weight_1`).
    let weightKg: Double
    let primaryType: PokeType
    let secondaryType: PokeType?
    let baseSpeed: Int

    var smallIconName: String {
        String(format: "PM_Small_%04d", id)
    }

    /// Ultra Beasts (`#793` Nihilego – `#799` Guzzlord, `#803` Poipole – `#806` Blacephalon).
    var isUltraBeast: Bool {
        (793...799).contains(dexNumber) || (803...806).contains(dexNumber)
    }

    /// Moon Stone evolutionary lines (Nidoran♀/♂, Clefairy, Jigglypuff, Skitty, Munna lines).
    var isMoonBallTarget: Bool {
        Self.moonBallDexNumbers.contains(dexNumber)
    }

    private static let moonBallDexNumbers: Set<Int> = [
        29, 30, 31,   // Nidoran♀ line
        32, 33, 34,   // Nidoran♂ line
        35, 36, 173,  // Clefairy line
        39, 40, 174,  // Jigglypuff line
        300, 301,     // Skitty line
        517, 518,     // Munna line
    ]

    static func loadAll(
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [CatchRatePokemon] {
        let lang = language.rawValue
        let sql = """
            SELECT a.PM_ID,
                   a.PM_ID_Dex1,
                   a.PM_Forme_ID,
                   b.PM_Name_\(lang) AS PMName,
                   b.PM_Name_0 AS PMNameFallback,
                   f.PM_Forme_\(lang) AS FormeName,
                   f.PM_Forme_0 AS FormeFallback,
                   a.PM_CatchRate,
                   a.PM_Weight_1,
                   a.Type1_ID,
                   a.Type2_ID,
                   a.BS_SPD
            FROM DB_PM_Basic a
            JOIN ID_PM_Name b ON b.PM_ID_Dex1 = a.PM_ID_Dex1
            LEFT JOIN ID_PM_Forme f ON f.PM_Forme_ID = a.PM_Forme_ID
            ORDER BY a.PM_ID_Dex1, a.PM_ID
            """
        let rows = try await database.rows(sql)
        var result: [CatchRatePokemon] = []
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

            result.append(CatchRatePokemon(
                id: id,
                dexNumber: dexNumber,
                name: fullName,
                catchRate: try row.int("PM_CatchRate"),
                weightKg: try row.double("PM_Weight_1"),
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

/// Encounter conditions for evaluating all 27 Poké Balls.
struct CatchRateConditions: Equatable, Hashable, Sendable {
    var foeLevel: Int = 50
    var selfLevel: Int = 50
    /// Remaining HP percentage (`1...100`).
    var remainingHPPercent: Int = 100
    var status: StatusCondition? = nil
    var turn: Int = 1
    var isNightOrCave: Bool = false
    var isSurfing: Bool = false
    var isFishing: Bool = false
    var isCaughtBefore: Bool = false
    var isSameSpeciesDifferentGender: Bool = false
}

/// Per-Poké Ball capture probability and confidence-level ball counts.
struct CatchRateBallResult: Identifiable, Hashable, Sendable {
    var id: Int { ball.rawValue }
    let ball: PokeBallKind
    let name: String
    /// Effective multiplier text (e.g. `"×3.5"`, `"+20"`, or `"100%"`).
    let modifierDescription: String
    /// Overall per-throw capture probability (`0.0...1.0`), including Critical Capture.
    let probability: Double
    /// Chance of triggering a Critical Capture on a throw (`0.0...1.0`).
    let criticalCaptureChance: Double
    /// Minimum throws needed to reach 50% / 90% / 99% cumulative capture probability (`nil` if `probability == 0`).
    let ballsFor50: Int?
    let ballsFor90: Int?
    let ballsFor99: Int?
}

/// Pure `nonisolated` Gen 6–7 Catch Rate & Critical Capture probability engine.
enum CatchRateEngine {
    static func statusMultiplier(for status: StatusCondition?) -> Double {
        switch status {
        case .none: 1.0
        case .sleep, .freeze: 2.5
        case .paralyze, .burn, .poison: 1.5
        }
    }

    /// Evaluates a single Poké Ball against `pokemon` under `conditions`.
    static func evaluate(
        ball: PokeBallKind,
        name: String,
        pokemon: CatchRatePokemon,
        conditions: CatchRateConditions
    ) -> CatchRateBallResult {
        if ball.isGuaranteed {
            return CatchRateBallResult(
                ball: ball,
                name: name,
                modifierDescription: "100%",
                probability: 1.0,
                criticalCaptureChance: 0.0,
                ballsFor50: 1,
                ballsFor90: 1,
                ballsFor99: 1
            )
        }

        let hpPct = Double(max(1, min(conditions.remainingHPPercent, 100))) / 100.0
        let hpFactor = (3.0 - 2.0 * hpPct) / 3.0
        let statusBonus = statusMultiplier(for: conditions.status)

        var effectiveCatchRate = Double(max(1, pokemon.catchRate))
        var ballBonus = 1.0
        let modifierDesc: String

        if ball == .heavy {
            let delta = heavyBallModifier(weightKg: pokemon.weightKg)
            effectiveCatchRate = max(1.0, effectiveCatchRate + Double(delta))
            modifierDesc = delta > 0 ? "+\(delta)" : "\(delta)"
        } else {
            ballBonus = ballMultiplier(ball: ball, pokemon: pokemon, conditions: conditions)
            modifierDesc = String(format: "×%.2g", ballBonus)
        }

        let a = hpFactor * effectiveCatchRate * ballBonus * statusBonus

        if a >= 255.0 {
            return CatchRateBallResult(
                ball: ball,
                name: name,
                modifierDescription: modifierDesc,
                probability: 1.0,
                criticalCaptureChance: 0.0,
                ballsFor50: 1,
                ballsFor90: 1,
                ballsFor99: 1
            )
        }

        let b = floor(65536.0 / pow(255.0 / a, 0.1875))
        let singleShake = min(max(b / 65536.0, 0.0), 1.0)
        let fourShakes = pow(singleShake, 4.0)

        // Gen 6–7 Critical Capture (assuming mid-late Pokédex multiplier ×2.0)
        let critRate = min(255.0, a * 2.0) / 6.0
        let critChance = min(max(floor(critRate) / 256.0, 0.0), 1.0)
        let overall = min(1.0, critChance * singleShake + (1.0 - critChance) * fourShakes)

        return CatchRateBallResult(
            ball: ball,
            name: name,
            modifierDescription: modifierDesc,
            probability: overall,
            criticalCaptureChance: critChance,
            ballsFor50: ballsNeeded(probability: overall, targetConfidence: 0.50),
            ballsFor90: ballsNeeded(probability: overall, targetConfidence: 0.90),
            ballsFor99: ballsNeeded(probability: overall, targetConfidence: 0.99)
        )
    }

    /// Evaluates all 27 Poké Balls for `pokemon` under `conditions`.
    static func evaluateAll(
        pokemon: CatchRatePokemon,
        conditions: CatchRateConditions,
        ballNames: [PokeBallKind : String]
    ) -> [CatchRateBallResult] {
        PokeBallKind.allCases.map { ball in
            evaluate(
                ball: ball,
                name: ballNames[ball] ?? ball.englishName,
                pokemon: pokemon,
                conditions: conditions
            )
        }
    }

    /// Gen 7 Heavy Ball additive catch-rate modifier by metric weight (kg).
    static func heavyBallModifier(weightKg: Double) -> Int {
        switch weightKg {
        case ..<100.0: -20
        case ..<200.0: 0
        case ..<300.0: 20
        default: 30
        }
    }

    /// Multiplicative Poké Ball bonus (Gen 7 rules).
    static func ballMultiplier(
        ball: PokeBallKind,
        pokemon: CatchRatePokemon,
        conditions: CatchRateConditions
    ) -> Double {
        switch ball {
        case .master, .park:
            return 255.0
        case .ultra:
            return 2.0
        case .great, .safari, .sport:
            return 1.5
        case .poke, .luxury, .premier, .heal, .cherish, .friend, .heavy:
            return 1.0
        case .net:
            let matchesType = pokemon.primaryType == .water || pokemon.primaryType == .bug
                || pokemon.secondaryType == .water || pokemon.secondaryType == .bug
            return matchesType ? 3.5 : 1.0
        case .dive:
            return (conditions.isSurfing || conditions.isFishing) ? 3.5 : 1.0
        case .nest:
            let foe = Double(max(1, min(conditions.foeLevel, 100)))
            return max(1.0, (41.0 - foe) / 10.0)
        case .repeatBall:
            return conditions.isCaughtBefore ? 3.5 : 1.0
        case .timer:
            let elapsed = Double(max(0, conditions.turn - 1))
            return min(4.0, 1.0 + elapsed * (1229.0 / 4096.0))
        case .dusk:
            return conditions.isNightOrCave ? 3.0 : 1.0
        case .quick:
            return conditions.turn <= 1 ? 5.0 : 1.0
        case .fast:
            return pokemon.baseSpeed >= 100 ? 4.0 : 1.0
        case .level:
            let selfLv = max(1, conditions.selfLevel)
            let foeLv = max(1, conditions.foeLevel)
            if selfLv >= 4 * foeLv { return 8.0 }
            if selfLv >= 2 * foeLv { return 4.0 }
            if selfLv > foeLv { return 2.0 }
            return 1.0
        case .lure:
            return conditions.isFishing ? 5.0 : 1.0
        case .love:
            return conditions.isSameSpeciesDifferentGender ? 8.0 : 1.0
        case .moon:
            return pokemon.isMoonBallTarget ? 4.0 : 1.0
        case .dream:
            return conditions.status == .sleep ? 4.0 : 1.0
        case .beast:
            return pokemon.isUltraBeast ? 5.0 : 0.1
        }
    }

    static func ballsNeeded(probability: Double, targetConfidence: Double) -> Int? {
        guard probability > 0 else { return nil }
        if probability >= targetConfidence || probability >= 1.0 { return 1 }
        let n = ceil(log(1.0 - targetConfidence) / log(1.0 - probability))
        return max(1, Int(n))
    }
}
