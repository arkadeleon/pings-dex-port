//
//  QuestModuleController.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit

/// The Quests module in one window.
final class QuestModuleController: ModuleController {
    let listState: ListState?
    private let filters = QuestFilters()
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .quest,
            table: ListTable<Quest>(autosaveName: "QuestTable", columns: QuestColumns.all, id: \.id),
            load: { [filters] database, language throws(DatabaseError) in
                filters.setOptions(try await QuestFilterQuery.load(in: database, language: language))
                return try await QuestQuery.all(in: database, language: language)
            },
            matches: { [filters] quest, state in
                filters.matches(quest) && quest.matches { state.matchesSearch($0) }
            },
            loadErrorTitle: String(localized: "Can’t Load Quests"),
            noMatchesTitle: String(localized: "No Matching Quests")
        ),
        context: context,
        state: listState!
    )

    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .quest,
        sections: QuestDetail.sections,
        context: context,
        errorTitle: String(localized: "Can’t Load Quest")
    ) { database, language, id throws(DatabaseError) in
        try await QuestDetail.load(id, in: database, language: language)
    }

    var layout: DexModuleLayout {
        .masterDetail(list: listViewController, detail: detailViewController)
    }

    init(context: DexWindowContext) {
        self.context = context
        listState = ListState(filterGroups: filters.groups)
    }
}

private enum QuestColumns {
    static var all: [TableColumnSpec<Quest>] {
        var columns: [TableColumnSpec<Quest>] = [
            .identifier("Number", width: 44, \.id),
            .text("Name", title: String(localized: "Quest", table: "Dex"), width: 220, isHideable: false, icon: \.typeIconName, \.name),
            TableColumnSpec(
                id: "Level",
                title: String(localized: "Level", table: "Dex"),
                width: 74,
                cell: { .text($0.level) },
                areInIncreasingOrder: { $0.levelID < $1.levelID }
            ),
            TableColumnSpec(
                id: "Key",
                title: String(localized: "Key", table: "Dex"),
                width: 44,
                cell: { .text($0.key) },
                areInIncreasingOrder: { $0.keySortOrder < $1.keySortOrder }
            ),
            TableColumnSpec(
                id: "Type",
                title: String(localized: "TypeLabel", table: "Dex"),
                width: 100,
                cell: { .icon($0.typeIconName, text: $0.type) },
                areInIncreasingOrder: { $0.typeID < $1.typeID }
            ),
            .text("Location", title: String(localized: "Location", table: "Dex"), width: 120, \.location),
            .number("Time", title: String(localized: "Time", table: "Dex"), width: 44, \.timeLimit),
        ]

        // Slots 1–4 are populated targets (`Mon5_ID` is unused in v1.3); slots 6–11 are intruders.
        for index in 0..<4 {
            columns.append(TableColumnSpec(
                id: "Monster\(index + 1)",
                title: String(localized: "Monster \(index + 1)"),
                width: 24,
                minWidth: 24,
                showsTitle: false,
                cell: { quest in
                    quest.monsterIconName(index).map {
                        .icon($0, text: "", accessibilityLabel: quest.monsterName(index))
                    } ?? .text("")
                },
                areInIncreasingOrder: nil
            ))
        }
        for index in 5..<11 {
            columns.append(TableColumnSpec(
                id: "Intruder\(index - 4)",
                title: String(localized: "Intruder \(index - 4)"),
                width: 24,
                minWidth: 24,
                showsTitle: false,
                cell: { quest in
                    quest.monsterIconName(index).map {
                        .icon($0, text: "", accessibilityLabel: quest.monsterName(index))
                    } ?? .text("")
                },
                areInIncreasingOrder: nil
            ))
        }

        columns += [
            .text("Objective", title: String(localized: "Objective", table: "Dex"), width: 220, \.goal),
            .number("Reward", title: String(localized: "Reward", table: "Dex"), width: 64, \.reward),
            .number("HRP", title: "HRP", width: 50, \.hunterRankPoints),
        ]
        return columns
    }
}
