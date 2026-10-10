//
//  GameLanguage.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/10.
//

import Foundation

/// The language of game data (item, monster, quest names…).
///
/// Localized columns end in a numeric suffix: `Itm_Name_0` is English, `Itm_Name_3` is
/// Japanese, and so on. Raw values are those suffixes (see `Tools/schema.md`).
nonisolated enum GameLanguage: Int, CaseIterable, Identifiable, Codable, Sendable {
    case english = 0
    case simplifiedChinese = 1
    case traditionalChinese = 2
    case japanese = 3
    case korean = 4
    case german = 5
    case french = 6
    case italian = 7
    case spanish = 8

    var id: Int { rawValue }

    /// The column for this language: `column(prefix: "Itm_Name_")` → `"Itm_Name_3"`.
    ///
    /// SQLite can't bind identifiers, so the result is spliced into SQL text. That's safe
    /// because the suffix comes from this enum, never from user input.
    func column(prefix: String) -> String {
        "\(prefix)\(rawValue)"
    }

    /// The language's name in that language, for pickers.
    var nativeName: String {
        switch self {
        case .english: "English"
        case .simplifiedChinese: "简体中文"
        case .traditionalChinese: "繁體中文"
        case .japanese: "日本語"
        case .korean: "한국어"
        case .german: "Deutsch"
        case .french: "Français"
        case .italian: "Italiano"
        case .spanish: "Español"
        }
    }

    /// The best match for the user's preferred languages, falling back to English.
    static func preferred(for identifiers: [String] = Locale.preferredLanguages) -> GameLanguage {
        for identifier in identifiers {
            if let language = GameLanguage(identifier: identifier) {
                return language
            }
        }
        return .english
    }

    /// Matches a BCP 47 identifier such as `ja-JP`, `zh-Hant-HK` or `zh-TW`.
    init?(identifier: String) {
        let language = Locale.Language(identifier: identifier)
        switch language.languageCode?.identifier {
        case "en": self = .english
        case "ja": self = .japanese
        case "ko": self = .korean
        case "de": self = .german
        case "fr": self = .french
        case "it": self = .italian
        case "es": self = .spanish
        case "zh":
            // Prefer the explicit script; otherwise infer it from the region.
            switch language.script?.identifier {
            case "Hant": self = .traditionalChinese
            case "Hans": self = .simplifiedChinese
            default:
                let region = language.region?.identifier
                self = ["TW", "HK", "MO"].contains(region) ? .traditionalChinese : .simplifiedChinese
            }
        default:
            return nil
        }
    }
}
