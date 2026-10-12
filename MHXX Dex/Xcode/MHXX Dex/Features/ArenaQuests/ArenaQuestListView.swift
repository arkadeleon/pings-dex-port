//
//  ArenaQuestListView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import SwiftUI

/// The arena quest list (the Windows app's arena form `h`, left-hand grid).
struct ArenaQuestListView: View {
    @Bindable var state: ArenaQuestListState
    @Binding var selection: ArenaQuest.ID?

    @Environment(AppModel.self) private var model

    @State private var quests: [ArenaQuest] = []
    @State private var loadError: DatabaseError?

    private var filteredQuests: [ArenaQuest] {
        let query = state.searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else {
            return quests
        }
        return quests.filter { $0.name.localizedStandardContains(query) }
    }

    var body: some View {
        List(filteredQuests, selection: $selection) { quest in
            IconRow(iconName: quest.iconName, title: quest.name, subtitle: quest.location)
        }
        .overlay {
            if let loadError {
                ContentUnavailableView {
                    Label("Can't Load Arena Quests", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(verbatim: String(describing: loadError))
                }
            } else if filteredQuests.isEmpty && !state.searchText.isEmpty {
                ContentUnavailableView.search(text: state.searchText)
            }
        }
        .searchable(text: $state.searchText)
        .navigationTitle(Text(Module.arenaQuest.title))
        .task(id: model.gameLanguage) {
            await load()
        }
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        do {
            quests = try await ArenaQuest.all(in: database, language: model.gameLanguage)
            loadError = nil
        } catch {
            loadError = error
        }
    }
}
