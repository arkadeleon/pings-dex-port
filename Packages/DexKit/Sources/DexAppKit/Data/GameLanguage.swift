//
//  GameLanguage.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import Foundation

/// The language of game data: the names of items, monsters, quests and so on.
///
/// Localized columns end in a numeric suffix, so `Itm_Name_0` is English and `Itm_Name_3` is
/// Japanese. The raw values are those suffixes, shared across all Ping's Dex databases.
public nonisolated enum GameLanguage: Int, CaseIterable, Sendable {
    case english = 0
    case simplifiedChinese = 1
    case traditionalChinese = 2
    case japanese = 3
    case korean = 4
    case german = 5
    case french = 6
    case italian = 7
    case spanish = 8

    /// The localized column for `prefix`: `column("Itm_Name_")` is `"Itm_Name_3"` in Japanese.
    ///
    /// SQLite can't bind identifiers, so the result is spliced into SQL text. That's safe
    /// because the suffix comes from this enum, never from user input.
    public func column(_ prefix: String) -> String {
        "\(prefix)\(rawValue)"
    }

    /// The language's name in itself, as language menus show it.
    public var nativeName: String {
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

    /// The best match for the user's preferred languages, or English.
    public static func preferred(from identifiers: [String] = Locale.preferredLanguages) -> GameLanguage {
        identifiers.lazy.compactMap(GameLanguage.init(identifier:)).first ?? .english
    }

    /// Matches a BCP 47 identifier such as `ja-JP`, `zh-Hant-HK` or `zh-TW`.
    public init?(identifier: String) {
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
            // The script decides; without one, the region does.
            switch language.script?.identifier {
            case "Hant": self = .traditionalChinese
            case "Hans": self = .simplifiedChinese
            default:
                self = ["TW", "HK", "MO"].contains(language.region?.identifier) ? .traditionalChinese : .simplifiedChinese
            }
        default:
            return nil
        }
    }
}
