//
//  PokeType.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit
import Foundation

/// One of the 18 Pokémon types matching `ID_ID_Type.ID_Type_ID` (`1...18`).
enum PokeType: Int, CaseIterable, Hashable, Codable, Sendable {
    case normal = 1
    case fighting = 2
    case flying = 3
    case poison = 4
    case ground = 5
    case rock = 6
    case bug = 7
    case ghost = 8
    case steel = 9
    case fire = 10
    case water = 11
    case grass = 12
    case electric = 13
    case psychic = 14
    case ice = 15
    case dragon = 16
    case dark = 17
    case fairy = 18

    /// Fallback English name when database names have not been loaded yet.
    var englishName: String {
        switch self {
        case .normal: "Normal"
        case .fighting: "Fighting"
        case .flying: "Flying"
        case .poison: "Poison"
        case .ground: "Ground"
        case .rock: "Rock"
        case .bug: "Bug"
        case .ghost: "Ghost"
        case .steel: "Steel"
        case .fire: "Fire"
        case .water: "Water"
        case .grass: "Grass"
        case .electric: "Electric"
        case .psychic: "Psychic"
        case .ice: "Ice"
        case .dragon: "Dragon"
        case .dark: "Dark"
        case .fairy: "Fairy"
        }
    }

    /// Official type color sampled from the original `Type_01_0`…`Type_18_0` assets.
    var rgb: (r: CGFloat, g: CGFloat, b: CGFloat) {
        switch self {
        case .normal:   (168 / 255, 168 / 255, 120 / 255) // #A8A878
        case .fighting: (192 / 255,  48 / 255,  40 / 255) // #C03028
        case .flying:   (168 / 255, 144 / 255, 240 / 255) // #A890F0
        case .poison:   (160 / 255,  64 / 255, 160 / 255) // #A040A0
        case .ground:   (224 / 255, 192 / 255, 104 / 255) // #E0C068
        case .rock:     (184 / 255, 160 / 255,  56 / 255) // #B8A038
        case .bug:      (168 / 255, 184 / 255,  32 / 255) // #A8B820
        case .ghost:    (112 / 255,  88 / 255, 152 / 255) // #705898
        case .steel:    (184 / 255, 184 / 255, 208 / 255) // #B8B8D0
        case .fire:     (240 / 255, 128 / 255,  48 / 255) // #F08030
        case .water:    (104 / 255, 144 / 255, 240 / 255) // #6890F0
        case .grass:    (120 / 255, 200 / 255,  80 / 255) // #78C850
        case .electric: (248 / 255, 208 / 255,  48 / 255) // #F8D030
        case .psychic:  (248 / 255,  88 / 255, 136 / 255) // #F85888
        case .ice:      (152 / 255, 216 / 255, 216 / 255) // #98D8D8
        case .dragon:   (112 / 255,  56 / 255, 248 / 255) // #7038F8
        case .dark:     (112 / 255,  88 / 255,  72 / 255) // #705848
        case .fairy:    (240 / 255, 166 / 255, 224 / 255) // #F0A6E0
        }
    }

    /// Background color for native Retina type pills.
    var badgeColor: NSColor {
        let (r, g, b) = rgb
        return NSColor(srgbRed: r, green: g, blue: b, alpha: 1)
    }

    /// High-contrast foreground text color computed from relative sRGB luminance.
    var foregroundColor: NSColor {
        isLightBackground
            ? NSColor(srgbRed: 0.14, green: 0.14, blue: 0.14, alpha: 1)
            : .white
    }

    var dexColor: DexColor {
        let (r, g, b) = rgb
        return DexColor(UInt8((r * 255).rounded()), UInt8((g * 255).rounded()), UInt8((b * 255).rounded()))
    }

    var dexForegroundColor: DexColor {
        isLightBackground ? DexColor(36, 36, 36) : .white
    }

    private var isLightBackground: Bool {
        let (r, g, b) = rgb
        return (0.2126 * r + 0.7152 * g + 0.0722 * b) > 0.68
    }

    /// Loads localized names for all 18 types from `ID_ID_Type`.
    static func localizedNames(
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [PokeType : String] {
        let col = "ID_Type_\(language.rawValue)"
        let rows = try await database.rows(
            "SELECT ID_Type_ID, \(col), ID_Type_0 FROM ID_ID_Type WHERE ID_Type_ID > 0 ORDER BY ID_Type_ID"
        )
        var result: [PokeType : String] = [:]
        result.reserveCapacity(18)
        for row in rows {
            let id = try row.int("ID_Type_ID")
            guard let type = PokeType(rawValue: id) else { continue }
            let localized = try row.optionalString(col)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let fallback = try row.optionalString("ID_Type_0") ?? type.englishName
            result[type] = (localized?.isEmpty == false) ? localized! : fallback
        }
        return result
    }
}

/// Normal vs Inverse Battle type effectiveness rules.
enum BattleRule: String, CaseIterable, Codable, Sendable {
    case normal
    case inverse

    var tableName: String {
        switch self {
        case .normal: "DB_NO_VS"
        case .inverse: "DB_NO_VS_I"
        }
    }
}

/// Complete 18×18 type effectiveness matrix loaded from `DB_NO_VS` or `DB_NO_VS_I`.
struct TypeEffectiveness: Equatable, Sendable {
    let rule: BattleRule
    /// Indexed as `[attacking.rawValue - 1][defending.rawValue - 1]`.
    private let matrix: [[Double]]

    init(rule: BattleRule, matrix: [[Double]]) {
        self.rule = rule
        self.matrix = matrix
    }

    /// Single-type effectiveness multiplier (`0`, `0.5`, `1`, or `2`).
    func multiplier(attacking: PokeType, defending: PokeType) -> Double {
        let a = attacking.rawValue - 1
        let d = defending.rawValue - 1
        guard matrix.indices.contains(a), matrix[a].indices.contains(d) else { return 1.0 }
        return matrix[a][d]
    }

    /// Combined single- or dual-type effectiveness multiplier (`0`, `0.25`, `0.5`, `1`, `2`, or `4`).
    func multiplier(attacking: PokeType, defending primary: PokeType, secondary: PokeType? = nil) -> Double {
        let first = multiplier(attacking: attacking, defending: primary)
        guard let secondary, secondary != primary else { return first }
        return first * multiplier(attacking: attacking, defending: secondary)
    }

    /// Loads the 18×18 matrix for `rule` from `pokedex.sqlite`.
    static func load(rule: BattleRule, in database: Database) async throws(DatabaseError) -> TypeEffectiveness {
        let rows = try await database.rows("SELECT * FROM \(rule.tableName) ORDER BY VS_ID")
        var matrix = Array(repeating: Array(repeating: 1.0, count: 18), count: 18)
        for row in rows {
            let attackingID = try row.int("VS_ID")
            guard (1...18).contains(attackingID) else { continue }
            for defendingID in 1...18 {
                matrix[attackingID - 1][defendingID - 1] = try row.double("Type\(defendingID)")
            }
        }
        return TypeEffectiveness(rule: rule, matrix: matrix)
    }
}
