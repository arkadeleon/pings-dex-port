//
//  HuntersForHireModuleController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/21.
//

import AppKit
import DexAppKit

/// The Hunters for Hire module in one window.
final class HuntersForHireModuleController: ModuleController {
    let listState: ListState?
    private let filters = HunterForHireFilters()
    private let navigator: Navigator

    /// Form `s`'s grid: number, level, quest, location, success and big success rates, fee and
    /// additional fee, and the two monster icons. Its search box matches quest names.
    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .huntersForHire,
            table: ListTable<HunterForHireQuest>(autosaveName: "HuntersForHireList", columns: Self.columns, id: \.id),
            load: { [filters] database, language throws(DatabaseError) in
                let options = try await HunterForHireFilters.options(in: database, language: language)
                let monsters = try await QuestFilterOptions.load(in: database, language: language).monsters
                filters.setOptions(levels: options.levels, locations: options.locations, monsters: monsters)
                return try await HunterForHireQuest.all(in: database, language: language)
            },
            matches: { [filters] quest, state in filters.matches(quest) && state.matchesSearch(quest.name) },
            loadErrorTitle: String(localized: "Can’t Load Hunters for Hire"),
            noMatchesTitle: String(localized: "No Matching Quests")
        ),
        navigator: navigator,
        state: listState!
    )
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .huntersForHire, sections: HunterForHireQuest.sections, navigator: navigator, errorTitle: String(localized: "Can’t Load Quest")
    ) { database, language, id throws(DatabaseError) in
        try await HunterForHireQuest.detail(id, in: database, language: language)
    }

    init(navigator: Navigator) {
        self.navigator = navigator
        listState = ListState(filterGroups: filters.groups)
    }

    private static var columns: [TableColumnSpec<HunterForHireQuest>] {
        var columns: [TableColumnSpec<HunterForHireQuest>] = [
            .identifier("Number", \.id),
            TableColumnSpec(
                id: "Level", title: String(localized: "Level", table: "Dex"), width: 70,
                cell: { .text($0.level) },
                areInIncreasingOrder: { $0.levelID < $1.levelID }
            ),
            .text("Name", title: String(localized: "Quest", table: "Dex"), width: 200, isHideable: false, \.name),
            .text("Location", title: String(localized: "Location", table: "Dex"), width: 100, \.location),
            .formattedNumber("Success", title: String(localized: "SuccessPercent", table: "Dex"), width: 50, value: \.success, text: { NumberText.percentOrDash($0.success) }),
            .formattedNumber("BigSuccess", title: String(localized: "BigSuccessPercent", table: "Dex"), width: 60, value: \.bigSuccess, text: { NumberText.percentOrDash($0.bigSuccess) }),
            // The exe's fee format is `#,##0`, which shows 0 as "0".
            .formattedNumber("Fee", title: String(localized: "ContractFee", table: "Dex"), width: 50, value: { Double($0.fee) }, text: { $0.fee.formatted() }),
            .formattedNumber("FeeMargin", title: String(localized: "AdditionalContractFee", table: "Dex"), width: 60, value: { Double($0.feeMargin) }, text: { $0.feeMargin.formatted() }),
        ]
        // Two icon columns, as the exe's monster image columns.
        for index in 0..<2 {
            columns.append(TableColumnSpec(
                id: "Monster\(index + 1)", title: String(localized: "Monster \(index + 1)"), width: 24, minWidth: 24, showsTitle: false,
                cell: { quest in quest.monsterIconName(index).map { .icon($0, text: "", accessibilityLabel: quest.monsterName(index)) } ?? .text("") },
                areInIncreasingOrder: nil
            ))
        }
        return columns
    }
}
