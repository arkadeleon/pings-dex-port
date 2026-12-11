//
//  AboutPanel.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit

/// The standard About panel with `Form_Menu_About`'s credits: the original PokéDex,
/// localization helpers, special thanks, references, Nintendo / Creatures / Game Freak /
/// Pokémon copyright, and the original CC BY-NC-ND 4.0 license.
@MainActor
enum AboutPanel {
    static func show() {
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
    }

    private static var credits: NSAttributedString {
        let text = NSMutableAttributedString()
        let body = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
        let heading = NSFont.boldSystemFont(ofSize: NSFont.smallSystemFontSize)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center

        func append(_ string: String, font: NSFont = body, link: String? = nil) {
            var attributes: [NSAttributedString.Key: Any] = [
                .font: font,
                .paragraphStyle: paragraph,
                .foregroundColor: NSColor.labelColor,
            ]
            if let link, let url = URL(string: link) {
                attributes[.link] = url
            }
            text.append(NSAttributedString(string: string, attributes: attributes))
        }

        func section(_ title: String, _ entries: [(name: String, role: String?, link: String?)]) {
            append(title + "\n", font: heading)
            for entry in entries {
                append(entry.name, link: entry.link)
                append((entry.role.map { " (\($0))" } ?? "") + "\n")
            }
            append("\n")
        }

        append(
            String(localized: "A Mac port of Ping’s PokéDex") + "\n",
            link: "https://sites.google.com/site/pingsdex/pingspokedex/"
        )
        append("\n")

        section(String(localized: "Localization"), [
            ("Racing", "日本語翻訳", "http://weibo.com/racing1129"),
            ("xunyi", "Deutschübersetzer", nil),
            ("Simon ZHANG", "traduction française", "https://www.facebook.com/qi.zhang.10"),
            ("Kefreddo", "Traduzione in italiano", nil),
            ("alukachu", "Traduzione in italiano", nil),
            ("Carlos", "traductor español", nil),
        ])

        section(String(localized: "SpThanks", table: "Dex"), [
            ("JohniX", "Dex advisor", nil),
            ("Freedom12", "Data entry", nil),
            ("CROD / longbb", "Artist", nil),
            ("vincent.lion / jaggy / pm_kb / Hippopo / Firedom", "Beta test", nil),
        ])

        section(String(localized: "Reference", table: "Dex"), [
            ("ポケモンずかん｜ポケモンだいすきクラブ", nil, "http://www.pokemon.jp/zukan/"),
            ("Pokédex | Pokemon.com", nil, "http://www.pokemon.com/us/pokedex/"),
            ("Project Pokemon", nil, "http://projectpokemon.org/"),
        ])

        append(String(localized: "Copyright", table: "Dex") + "\n", font: heading)
        append("Copyright © 1995-2016 Nintendo, Creatures, Gamefreak and Pokémon Inc.\n\n")
        append(String(localized: "The original Dex is licensed under "))
        append("CC BY-NC-ND 4.0", link: "http://creativecommons.org/licenses/by-nc-nd/4.0/")
        append(".")
        return text
    }
}
