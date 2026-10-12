//
//  QuestListView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import SwiftUI

/// The quest list (the Windows app's quest form `c`) with its filters.
struct QuestListView: View {
    @Binding var selection: Quest.ID?

    @Environment(AppModel.self) private var model

    @State private var quests: [Quest] = []
    @State private var options = QuestFilterOptions()
    @State private var filter = QuestFilter()
    @State private var loadError: DatabaseError?
    @State private var searchText = ""

    private var filteredQuests: [Quest] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        return quests.filter { quest in
            filter.matches(quest) && (query.isEmpty || quest.name.localizedStandardContains(query))
        }
    }

    var body: some View {
        let filteredQuests = filteredQuests
        List(filteredQuests, selection: $selection) { quest in
            QuestRow(quest: quest)
        }
        .overlay {
            if let loadError {
                ContentUnavailableView {
                    Label("Can't Load Quests", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(verbatim: String(describing: loadError))
                }
            } else if filteredQuests.isEmpty && !quests.isEmpty {
                if searchText.isEmpty {
                    ContentUnavailableView("No Matching Quests", systemImage: "line.3.horizontal.decrease.circle")
                } else {
                    ContentUnavailableView.search(text: searchText)
                }
            }
        }
        .searchable(text: $searchText)
        .toolbar {
            ToolbarItem {
                QuestFilterMenu(filter: $filter, options: options)
            }
        }
        .navigationTitle(Text(Module.quest.title))
        .task(id: model.gameLanguage) {
            await load()
        }
    }

    private func load() async {
        guard let database = model.database else {
            return
        }
        let language = model.gameLanguage
        do {
            quests = try await Quest.all(in: database, language: language)
            loadError = nil
        } catch {
            loadError = error
        }
        options = (try? await QuestFilterOptions.load(in: database, language: language)) ?? QuestFilterOptions()
    }
}

/// Icon, name, level and location, plus a key/urgent marker.
private struct QuestRow: View {
    let quest: Quest

    var body: some View {
        IconRow(iconName: quest.iconName, title: quest.name, subtitle: "\(quest.level) · \(quest.location)") {
            if let key = quest.key {
                Text(key)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.tint.opacity(0.2), in: Capsule())
            }
        }
    }
}

/// Names for the filter pickers, loaded from the database in the game language.
struct QuestFilterOptions: Sendable {
    var levelGroups: [FilterOption<Int>] = []
    var types: [FilterOption<Int>] = []
    var locations: [FilterOption<Int>] = []
    var monsters: [FilterOption<Int>] = []

    static func load(in database: Database, language: GameLanguage) async throws(DatabaseError) -> QuestFilterOptions {
        func options(_ sql: String) async throws(DatabaseError) -> [FilterOption<Int>] {
            try await database.rows(sql).map { row throws(DatabaseError) in
                FilterOption(id: try row.int("ID"), title: try row.string("Name"))
            }
        }
        var result = QuestFilterOptions()
        result.levelGroups = try await options(
            "SELECT Qst_Lv_ID AS ID, \(language.column(prefix: "Qst_Lv_")) AS Name FROM ID_Qst_Lv WHERE Qst_Lv_ID BETWEEN 1 AND 12 ORDER BY Qst_Lv_ID"
        )
        result.types = try await options(
            "SELECT Qst_Type_ID AS ID, \(language.column(prefix: "Qst_Type_")) AS Name FROM ID_Qst_Type WHERE Qst_Type_ID > 0 ORDER BY Qst_Type_ID"
        )
        result.locations = try await options(
            "SELECT Loc_ID AS ID, \(language.column(prefix: "Loc_Name_")) AS Name FROM ID_Loc_Name WHERE Loc_ID BETWEEN 1 AND 27 ORDER BY Loc_ID"
        )
        let large = try await options("""
            SELECT Mon_ID AS ID, \(language.column(prefix: "Mon_Name_")) AS Name FROM ID_Mon_Name
            WHERE Mon_ID BETWEEN \(QuestFilter.lastSmallMonsterID + 1) AND \(Monster.maximumListedID) ORDER BY Mon_ID
            """)
        result.monsters = [FilterOption(id: QuestFilter.smallMonsters, title: String(localized: "Minions", table: "Dex"))] + large
        return result
    }
}

private struct QuestFilterMenu: View {
    @Binding var filter: QuestFilter
    let options: QuestFilterOptions

    @Environment(AppModel.self) private var model

    var body: some View {
        Menu {
            Section {
                ForEach(1...7, id: \.self) { icon in
                    Toggle(isOn: Binding {
                        filter.icons.contains(icon)
                    } set: { isOn in
                        if isOn {
                            filter.icons.insert(icon)
                        } else {
                            filter.icons.remove(icon)
                        }
                    }) {
                        Label {
                            Text(verbatim: "\(icon)")
                        } icon: {
                            GameIcon("QstIcon_\(icon)")
                        }
                    }
                }
            }
            Section {
                Toggle(isOn: $filter.keyOnly) {
                    Text("Key", tableName: "Dex")
                }
                Toggle(isOn: $filter.talkOnly) {
                    Label {
                        Text("Starts from a Conversation")
                    } icon: {
                        GameIcon("QstIcon_8")
                    }
                }
            }
            Section {
                choice(LocalizedStringResource("Level", table: "Dex"), options.levelGroups, $filter.levelGroup, sorted: false)
                choice(LocalizedStringResource("TypeLabel", table: "Dex"), options.types, $filter.typeID, sorted: true)
                choice(LocalizedStringResource("Location", table: "Dex"), options.locations, $filter.locationID, sorted: true)
                choice(LocalizedStringResource("Monster", table: "Dex"), options.monsters, $filter.monsterID, sorted: true)
            }
            Button("Reset Filters", systemImage: "arrow.counterclockwise") {
                filter = QuestFilter()
            }
            .disabled(!filter.isActive)
        } label: {
            Label {
                Text("Filter", tableName: "Dex")
            } icon: {
                Image(systemName: filter.isActive
                      ? "line.3.horizontal.decrease.circle.fill"
                      : "line.3.horizontal.decrease.circle")
            }
        }
    }

    /// A single-choice picker with an "All" option, like the Windows app's checkbox + combo pairs.
    private func choice(
        _ title: LocalizedStringResource,
        _ options: [FilterOption<Int>],
        _ selection: Binding<Int?>,
        sorted: Bool
    ) -> some View {
        let displayed = sorted && model.sortFilterListsAlphabetically
            ? options.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
            : options
        return Picker(selection: selection) {
            Text("All").tag(Int?.none)
            ForEach(displayed) { option in
                Text(option.title).tag(Optional(option.id))
            }
        } label: {
            Text(title)
        }
        .pickerStyle(.menu)
    }
}
