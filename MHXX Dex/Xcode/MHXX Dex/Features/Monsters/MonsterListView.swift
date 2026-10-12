//
//  MonsterListView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import SwiftUI

/// The monster list (the Windows app's monster form `w`, left-hand grid).
struct MonsterListView: View {
    @Binding var selection: Monster.ID?

    @Environment(AppModel.self) private var model

    @State private var monsters: [Monster] = []
    @State private var loadError: DatabaseError?
    @State private var searchText = ""

    private var filteredMonsters: [Monster] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else {
            return monsters
        }
        return monsters.filter { $0.name.localizedStandardContains(query) }
    }

    var body: some View {
        List(filteredMonsters, selection: $selection) { monster in
            IconRow(iconName: monster.iconName, title: monster.name)
        }
        .overlay {
            if let loadError {
                ContentUnavailableView {
                    Label("Can't Load Monsters", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(verbatim: String(describing: loadError))
                }
            } else if filteredMonsters.isEmpty && !searchText.isEmpty {
                ContentUnavailableView.search(text: searchText)
            }
        }
        .searchable(text: $searchText)
        .navigationTitle(Text(Module.monster.title))
        .task(id: model.gameLanguage) {
            await load()
        }
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        do {
            monsters = try await Monster.all(in: database, language: model.gameLanguage)
            loadError = nil
        } catch {
            loadError = error
        }
    }
}
