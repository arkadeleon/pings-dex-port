//
//  GameVersion.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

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
        String(localized: String.LocalizationValue("GameID\(rawValue)"), table: "Dex")
    }
}
