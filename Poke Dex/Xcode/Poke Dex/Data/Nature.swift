//
//  Nature.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import DexAppKit
import Foundation

/// One of the 5 Berry flavors associated with Pokémon Natures.
enum BerryFlavor: Int, CaseIterable, Hashable, Codable, Sendable {
    case spicy = 0
    case sour
    case sweet
    case dry
    case bitter

    /// Localized flavor name.
    var title: String {
        switch self {
        case .spicy: String(localized: "Spicy")
        case .sour: String(localized: "Sour")
        case .sweet: String(localized: "Sweet")
        case .dry: String(localized: "Dry")
        case .bitter: String(localized: "Bitter")
        }
    }

    /// The stat boosted (+10%) when a Nature likes this flavor, or lowered (−10%) when disliked.
    var stat: PokeStat {
        switch self {
        case .spicy: .attack
        case .sour: .defense
        case .sweet: .speed
        case .dry: .spAttack
        case .bitter: .spDefense
        }
    }

    /// The Berry flavor associated with one of the 5 Nature-affected stats (`nil` for HP).
    init?(stat: PokeStat) {
        switch stat {
        case .hp: return nil
        case .attack: self = .spicy
        case .defense: self = .sour
        case .speed: self = .sweet
        case .spAttack: self = .dry
        case .spDefense: self = .bitter
        }
    }

    /// Official-inspired badge color for the flavor.
    var badgeColor: DexColor {
        switch self {
        case .spicy:  DexColor(224,  96,  64)
        case .sour:   DexColor(216, 168,  32)
        case .sweet:  DexColor(224, 112, 168)
        case .dry:    DexColor( 72, 144, 224)
        case .bitter: DexColor( 88, 176,  88)
        }
    }
}

/// One of the 25 Pokémon Natures loaded from `DB_NO_NT` joined with `ID_NT_Name`.
struct Nature: Identifiable, Hashable, Sendable {
    let id: Int
    let name: String
    /// Fractional stat modifiers (`+0.1`, `-0.1`, or `0.0`).
    let attack: Double
    let defense: Double
    let spAttack: Double
    let spDefense: Double
    let speed: Double

    /// The 5 stats that Natures can modify (HP is never modified by a Nature).
    static let modifiableStats: [PokeStat] = [.attack, .defense, .spAttack, .spDefense, .speed]

    /// Fractional modifier (`+0.1`, `-0.1`, or `0.0`) for `stat`.
    func modifier(for stat: PokeStat) -> Double {
        switch stat {
        case .hp: 0
        case .attack: attack
        case .defense: defense
        case .spAttack: spAttack
        case .spDefense: spDefense
        case .speed: speed
        }
    }

    /// Stat multiplier (`1.1`, `0.9`, or `1.0`) for `stat`.
    func multiplier(for stat: PokeStat) -> Double {
        1.0 + modifier(for: stat)
    }

    /// The stat increased by 10%, or `nil` for a neutral Nature.
    var increasedStat: PokeStat? {
        Self.modifiableStats.first { modifier(for: $0) > 0.01 }
    }

    /// The stat decreased by 10%, or `nil` for a neutral Nature.
    var decreasedStat: PokeStat? {
        Self.modifiableStats.first { modifier(for: $0) < -0.01 }
    }

    /// `true` when the Nature leaves all stats unchanged (`Hardy`, `Docile`, `Serious`, `Bashful`, `Quirky`).
    var isNeutral: Bool {
        increasedStat == nil && decreasedStat == nil
    }

    /// The Berry flavor liked by Pokémon with this Nature, or `nil` for neutral Natures.
    var likedFlavor: BerryFlavor? {
        increasedStat.flatMap(BerryFlavor.init(stat:))
    }

    /// The Berry flavor disliked by Pokémon with this Nature, or `nil` for neutral Natures.
    var dislikedFlavor: BerryFlavor? {
        decreasedStat.flatMap(BerryFlavor.init(stat:))
    }

    /// Loads all 25 Natures from `DB_NO_NT` joined with `ID_NT_Name` in `language`.
    static func all(
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [Nature] {
        let nameCol = "NT_Name_\(language.rawValue)"
        let sql = """
            SELECT nt.NT_ID,
                   nm.\(nameCol) AS LocalizedName,
                   nm.NT_Name_0 AS FallbackName,
                   nt.BS_ATK,
                   nt.BS_DEF,
                   nt.BS_SPATK,
                   nt.BS_SPDEF,
                   nt.BS_SPD
            FROM DB_NO_NT nt
            JOIN ID_NT_Name nm ON nm.NT_ID = nt.NT_ID
            ORDER BY nt.NT_ID
            """
        let rows = try await database.rows(sql)
        var result: [Nature] = []
        result.reserveCapacity(rows.count)
        for row in rows {
            let id = try row.int("NT_ID")
            let localized = try row.optionalString("LocalizedName")?.trimmingCharacters(in: .whitespacesAndNewlines)
            let fallback = try row.optionalString("FallbackName") ?? "#\(id)"
            let name = (localized?.isEmpty == false) ? localized! : fallback
            result.append(Nature(
                id: id,
                name: name,
                attack: try row.double("BS_ATK"),
                defense: try row.double("BS_DEF"),
                spAttack: try row.double("BS_SPATK"),
                spDefense: try row.double("BS_SPDEF"),
                speed: try row.double("BS_SPD")
            ))
        }
        return result
    }
}
