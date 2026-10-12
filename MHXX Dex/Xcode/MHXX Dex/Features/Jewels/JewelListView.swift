//
//  JewelListView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import SwiftUI

/// The decoration list (the Windows app's decoration form `j`).
struct JewelListView: View {
    @Binding var selection: Jewel.ID?

    @Environment(AppModel.self) private var model

    @State private var jewels: [Jewel] = []
    @State private var recipeNumbers: [Jewel.ID: Int] = [:]
    @State private var loadError: DatabaseError?
    @State private var searchText = ""
    @State private var slots = Set(1...3)

    private var filteredJewels: [Jewel] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        return jewels.filter { jewel in
            slots.contains(jewel.slots)
                && (query.isEmpty
                    || jewel.name.localizedStandardContains(query)
                    || jewel.skills.contains { $0.tree.localizedStandardContains(query) })
        }
    }

    var body: some View {
        List(filteredJewels, selection: $selection) { jewel in
            JewelRow(jewel: jewel, recipe: recipeNumbers[jewel.id])
        }
        .overlay {
            if let loadError {
                ContentUnavailableView {
                    Label("Can't Load Decorations", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(verbatim: String(describing: loadError))
                }
            } else if filteredJewels.isEmpty && !jewels.isEmpty {
                if searchText.isEmpty {
                    ContentUnavailableView("No Matching Decorations", systemImage: "line.3.horizontal.decrease.circle")
                } else {
                    ContentUnavailableView.search(text: searchText)
                }
            }
        }
        .searchable(text: $searchText)
        .toolbar {
            ToolbarItem {
                FilterMenu(
                    title: LocalizedStringResource("Slot", table: "Dex"),
                    options: (1...3).map { FilterOption(id: $0, title: "\($0)") },
                    selection: $slots
                )
            }
        }
        .navigationTitle(Text(Module.decoration.title))
        .task(id: model.gameLanguage) {
            await load()
        }
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        do {
            jewels = try await Jewel.all(in: database, language: model.gameLanguage)
            recipeNumbers = Jewel.recipeNumbers(jewels)
            loadError = nil
        } catch {
            loadError = error
        }
    }
}

/// Name, skill points and slots.
private struct JewelRow: View {
    let jewel: Jewel
    let recipe: Int?

    var body: some View {
        IconRow(iconName: jewel.iconName, title: title, subtitle: skills) {
            SlotBadge(slots: jewel.slots)
        }
    }

    private var title: String {
        guard let recipe else {
            return jewel.name
        }
        return "\(jewel.name) (\(String(localized: "Recipe \(recipe)")))"
    }

    private var skills: String {
        jewel.skills
            .map { "\($0.tree) \($0.points.formatted(.number.sign(strategy: .always())))" }
            .joined(separator: ", ")
    }
}
