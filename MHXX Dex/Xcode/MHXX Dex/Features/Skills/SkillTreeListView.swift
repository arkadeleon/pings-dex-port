//
//  SkillTreeListView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import SwiftUI

/// The skill trees (the Windows app's skill form `e`).
struct SkillTreeListView: View {
    @Bindable var state: SkillTreeListState
    @Binding var selection: SkillTree.ID?

    @Environment(AppModel.self) private var model

    @State private var trees: [SkillTree] = []
    @State private var loadError: DatabaseError?

    private var filteredTrees: [SkillTree] {
        let query = state.searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else {
            return trees
        }
        return trees.filter { $0.name.localizedStandardContains(query) }
    }

    var body: some View {
        List(filteredTrees, selection: $selection) { tree in
            Text(tree.name)
        }
        .overlay {
            if let loadError {
                ContentUnavailableView {
                    Label("Can't Load Skills", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(verbatim: String(describing: loadError))
                }
            } else if filteredTrees.isEmpty && !state.searchText.isEmpty {
                ContentUnavailableView.search(text: state.searchText)
            }
        }
        .searchable(text: $state.searchText)
        .navigationTitle(Text(Module.skill.title))
        .task(id: model.gameLanguage) {
            await load()
        }
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        do {
            trees = try await SkillTree.all(in: database, language: model.gameLanguage)
            loadError = nil
        } catch {
            loadError = error
        }
    }
}
