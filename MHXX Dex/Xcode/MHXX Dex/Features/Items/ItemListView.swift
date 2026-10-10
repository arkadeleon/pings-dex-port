//
//  ItemListView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/10.
//

import SwiftUI

/// The item list (the Windows app's item form `d`, left-hand grid).
struct ItemListView: View {
    @Binding var selection: Item.ID?

    @Environment(AppModel.self) private var model

    @State private var items: [Item] = []
    @State private var loadError: DatabaseError?
    @State private var searchText = ""
    @State private var rarities: Set<Int> = []

    private var rarityOptions: [FilterOption<Int>] {
        Set(items.map(\.rarity)).sorted().map { FilterOption(id: $0, title: String($0)) }
    }

    private var filteredItems: [Item] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        return items.filter { item in
            rarities.contains(item.rarity)
                && (query.isEmpty || item.name.localizedStandardContains(query))
        }
    }

    var body: some View {
        List(filteredItems, selection: $selection) { item in
            IconRow(iconName: item.iconName, title: item.name) {
                RarityBadge(rarity: item.rarity)
            }
        }
        .overlay {
            if let loadError {
                ContentUnavailableView {
                    Label("Can't Load Items", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(verbatim: String(describing: loadError))
                }
            } else if filteredItems.isEmpty && !searchText.isEmpty {
                ContentUnavailableView.search(text: searchText)
            }
        }
        .searchable(text: $searchText)
        .toolbar {
            ToolbarItem {
                FilterMenu(
                    title: LocalizedStringResource("Rare", table: "Dex"),
                    options: rarityOptions,
                    selection: $rarities
                )
            }
        }
        .navigationTitle(Text(Module.item.title))
        .task(id: model.gameLanguage) {
            await load()
        }
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        do {
            let loaded = try await Item.all(in: database, language: model.gameLanguage)
            // Keep the rarity filter across language changes; start with everything selected.
            if items.isEmpty {
                rarities = Set(loaded.map(\.rarity))
            }
            items = loaded
            loadError = nil
        } catch {
            loadError = error
        }
    }
}
