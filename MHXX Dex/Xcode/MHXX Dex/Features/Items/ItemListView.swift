//
//  ItemListView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/10.
//

import SwiftUI

/// The item list (the Windows app's item form `d`, left-hand grid).
struct ItemListView: View {
    @Bindable var state: ItemListState
    @Binding var selection: Item.ID?

    @Environment(AppModel.self) private var model

    @State private var items: [Item] = []
    @State private var loadError: DatabaseError?

    private var filteredItems: [Item] {
        let query = state.searchText.trimmingCharacters(in: .whitespaces)
        return items.filter { item in
            state.rarities.contains(item.rarity)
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
            } else if filteredItems.isEmpty && !state.searchText.isEmpty {
                ContentUnavailableView.search(text: state.searchText)
            }
        }
        .searchable(text: $state.searchText)
        .toolbar {
            ToolbarItem {
                FilterMenu(
                    title: LocalizedStringResource("Rare", table: "Dex"),
                    options: Item.rarities.map { FilterOption(id: $0, title: String($0)) },
                    selection: $state.rarities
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
            items = try await Item.all(in: database, language: model.gameLanguage)
            loadError = nil
        } catch {
            loadError = error
        }
    }
}
