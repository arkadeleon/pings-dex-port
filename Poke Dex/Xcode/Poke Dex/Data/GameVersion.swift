//
//  GameVersion.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import DexAppKit
import Foundation

/// One of the 16 Pokémon game version groups that have a dedicated learnset table (`DB_PM_MV<id>`).
///
/// Raw values match the `GameID` suffixes in `pokedex.sqlite`, `Dex.xcstrings` (`GameID<id>`),
/// and `GameImages.xcassets` (`GameID_<id>`).
enum GameVersion: Int, CaseIterable, Codable, Sendable {
    case redGreenBlue = 1
    case yellow = 4
    case goldSilver = 5
    case crystal = 7
    case rubySapphire = 8
    case fireRedLeafGreen = 10
    case emerald = 12
    case diamondPearl = 13
    case platinum = 15
    case heartGoldSoulSilver = 16
    case blackWhite = 18
    case black2White2 = 20
    case xy = 22
    case omegaRubyAlphaSapphire = 24
    case sunMoon = 26
    case ultraSunUltraMoon = 28

    /// Default version for new installs: Gen 7 Ultra Sun / Ultra Moon.
    static let `default`: GameVersion = .ultraSunUltraMoon

    /// SQLite table holding Pokémon learnsets for this version (`DB_PM_MV1` … `DB_PM_MV28`).
    var learnsetTableName: String {
        "DB_PM_MV\(rawValue)"
    }

    /// Version icon in `GameImages.xcassets` (`GameVersions/GameID_<id>`).
    var iconName: String {
        "GameID_\(rawValue)"
    }

    /// The generation number (1–7) this version belongs to.
    var generation: Int {
        switch self {
        case .redGreenBlue, .yellow: 1
        case .goldSilver, .crystal: 2
        case .rubySapphire, .fireRedLeafGreen, .emerald: 3
        case .diamondPearl, .platinum, .heartGoldSoulSilver: 4
        case .blackWhite, .black2White2: 5
        case .xy, .omegaRubyAlphaSapphire: 6
        case .sunMoon, .ultraSunUltraMoon: 7
        }
    }

    /// Localized display name from the `Dex` string table (e.g. "Gen7 - Ultra Sun / Ultra Moon").
    var title: String {
        Bundle.main.localizedString(forKey: "GameID\(rawValue)", value: nil, table: "Dex")
    }

    /// Loads individual game version names (`1...29`) from `ID_ID_Game` for the given language.
    static func databaseNames(
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [Int : String] {
        let col = "ID_Game_\(language.rawValue)"
        let rows = try await database.rows(
            "SELECT ID_Game_ID, \(col), ID_Game_0 FROM ID_ID_Game WHERE ID_Game_ID > 0 ORDER BY ID_Game_ID"
        )
        var result: [Int : String] = [:]
        for row in rows {
            let id = try row.int("ID_Game_ID")
            let localized = try row.optionalString(col)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let fallback = try row.optionalString("ID_Game_0") ?? ""
            result[id] = (localized?.isEmpty == false) ? localized! : fallback
        }
        return result
    }
}
