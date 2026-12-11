//
//  WikiLinks.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// The 8 online Pokémon wikis from `Form_Main`'s Help ▸ Online Wiki submenu.
@MainActor
final class WikiLinks: NSObject {
    static let shared = WikiLinks()

    struct Entry: Sendable {
        let title: String
        let urlString: String
        let flagImageName: String
    }

    static let entries: [Entry] = [
        Entry(title: "Bulbapedia (English)", urlString: "https://bulbapedia.bulbagarden.net/", flagImageName: "Flag_enUS"),
        Entry(title: "神奇宝贝百科 (中文)", urlString: "https://wiki.52poke.com/", flagImageName: "Flag_zhCN"),
        Entry(title: "ポケモンWiki (日本語)", urlString: "https://wiki.xn--rckteqa2e.com/", flagImageName: "Flag_jaJP"),
        Entry(title: "포켓몬 위키 (한국어)", urlString: "https://ko.pokemon.wikia.com/", flagImageName: "Flag_koKR"),
        Entry(title: "PokéWiki (Deutsch)", urlString: "https://pokewiki.de/", flagImageName: "Flag_deDE"),
        Entry(title: "Poképédia (Français)", urlString: "https://www.pokepedia.fr/", flagImageName: "Flag_frFR"),
        Entry(title: "Pokémon Central (Italiano)", urlString: "https://wiki.pokemoncentral.it/", flagImageName: "Flag_itIT"),
        Entry(title: "Pokéteca (Español)", urlString: "https://poketeca.com/", flagImageName: "Flag_esES"),
    ]

    func makeHelpMenuItems() -> [NSMenuItem] {
        let submenu = NSMenu(title: String(localized: "OnlineWiki", table: "Dex"))
        for (index, entry) in Self.entries.enumerated() {
            let item = NSMenuItem(title: entry.title, action: #selector(openWiki(_:)), keyEquivalent: "")
            item.target = self
            item.tag = index
            if let image = NSImage(named: entry.flagImageName)?.copy() as? NSImage {
                image.size = NSSize(width: 16, height: 16)
                item.image = image
            }
            submenu.addItem(item)
        }
        let parent = NSMenuItem(title: submenu.title, action: nil, keyEquivalent: "")
        parent.submenu = submenu
        return [parent]
    }

    @objc private func openWiki(_ sender: NSMenuItem) {
        guard Self.entries.indices.contains(sender.tag),
              let url = URL(string: Self.entries[sender.tag].urlString) else { return }
        NSWorkspace.shared.open(url)
    }
}
