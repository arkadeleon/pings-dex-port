//
//  HuntersForHireModuleController.swift
//  MH4G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit

/// The Hunters for Hire module in one window.
final class HuntersForHireModuleController: ModuleController {
    let listState: ListState?
    private let filters = HunterForHireFilters()
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .huntersForHire,
            table: ListTable<HunterForHireQuest>(autosaveName: "HuntersForHireList", columns: HuntersForHireColumns.columns, id: \.id),
            load: { [filters] database, language throws(DatabaseError) in
                let options = try await HunterForHireQueries.filterOptions(in: database, language: language)
                let monsters = try await QuestQueries.filterOptions(in: database, language: language).monsters
                filters.setOptions(levels: options.levels, locations: options.locations, monsters: monsters)
                return try await HunterForHireQueries.all(in: database, language: language)
            },
            matches: { [filters] quest, state in filters.matches(quest) && state.matchesSearch(quest.name) },
            loadErrorTitle: String(localized: "Can’t Load Hunters for Hire"),
            noMatchesTitle: String(localized: "No Matching Quests")
        ),
        context: context,
        state: listState!
    )

    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .huntersForHire,
        sections: HunterForHireQueries.sections,
        context: context,
        errorTitle: String(localized: "Can’t Load Quest")
    ) { database, language, id throws(DatabaseError) in
        try await HunterForHireQueries.detail(id, in: database, language: language)
    }

    var layout: DexModuleLayout {
        .masterDetail(list: listViewController, detail: detailViewController)
    }

    init(context: DexWindowContext) {
        self.context = context
        listState = ListState(filterGroups: filters.groups)
    }
}

private enum HuntersForHireColumns {
    static var columns: [TableColumnSpec<HunterForHireQuest>] {
        var columns: [TableColumnSpec<HunterForHireQuest>] = [
            .identifier("Number", \.id),
            TableColumnSpec(
                id: "Level",
                title: String(localized: "Level", table: "Dex"),
                width: 70,
                cell: { .text($0.level) },
                areInIncreasingOrder: { $0.levelID < $1.levelID }
            ),
            .text("Name", title: String(localized: "Quest", table: "Dex"), width: 200, isHideable: false, \.name),
            .text("Location", title: String(localized: "Location", table: "Dex"), width: 100, \.location),
            .formattedNumber(
                "Success",
                title: String(localized: "SuccessPercent", table: "Dex"),
                width: 50,
                value: \.success,
                text: { NumberText.percentOrDash($0.success) }
            ),
            .formattedNumber(
                "BigSuccess",
                title: String(localized: "BigSuccessPercent", table: "Dex"),
                width: 60,
                value: \.bigSuccess,
                text: { NumberText.percentOrDash($0.bigSuccess) }
            ),
            .formattedNumber(
                "Fee",
                title: String(localized: "ContractFee", table: "Dex"),
                width: 50,
                value: { Double($0.fee) },
                text: { $0.fee.formatted() }
            ),
            .formattedNumber(
                "FeeMargin",
                title: String(localized: "AdditionalContractFee", table: "Dex"),
                width: 60,
                value: { Double($0.feeMargin) },
                text: { $0.feeMargin.formatted() }
            ),
        ]
        for index in 0..<2 {
            columns.append(TableColumnSpec(
                id: "Monster\(index + 1)",
                title: String(localized: "Monster \(index + 1)"),
                width: 24,
                minWidth: 24,
                showsTitle: false,
                cell: { quest in
                    quest.monsterIconName(index).map { .icon($0, text: "", accessibilityLabel: quest.monsterName(index)) } ?? .text("")
                },
                areInIncreasingOrder: nil
            ))
        }
        return columns
    }
}
