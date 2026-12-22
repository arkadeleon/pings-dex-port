//
//  MeowcenariesModuleController.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit

/// The Meowcenaries module in one window.
final class MeowcenariesModuleController: ModuleController {
    let listState: ListState?
    private let filters = MeowcenariesFilters()
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .meowcenaries,
            table: ListTable<MeowcenariesReward>(
                autosaveName: "MeowcenariesList",
                columns: [
                    .identifier("Number", width: 50, \.id),
                    .text("Location", title: String(localized: "Location", table: "Dex"), width: 120, \.location),
                    TableColumnSpec(
                        id: "Target",
                        title: String(localized: "Target", table: "Dex"),
                        width: 24,
                        minWidth: 24,
                        showsTitle: false,
                        cell: { .icon($0.targetIconName, text: "", accessibilityLabel: $0.targetAccessibilityLabel) },
                        areInIncreasingOrder: { $0.icon < $1.icon }
                    ),
                    TableColumnSpec(
                        id: "Rank",
                        title: String(localized: "Rank"),
                        width: 80,
                        cell: { .text($0.rank) },
                        areInIncreasingOrder: { $0.rankID < $1.rankID }
                    ),
                    .text("Name", title: String(localized: "Item", table: "Dex"), width: 180, isHideable: false, icon: \.itemIconName, \.itemName),
                    .number("Qty", title: String(localized: "Quantity", table: "Dex"), width: 50, \.quantity),
                    .formattedNumber(
                        "Pct",
                        title: String(localized: "Probability", table: "Dex"),
                        width: 60,
                        value: \.chance,
                        text: { NumberText.percentOrDash($0.chance) }
                    ),
                ],
                id: \.id
            ),
            load: { [filters] database, language throws(DatabaseError) in
                let options = try await MeowcenariesFilterQuery.load(in: database, language: language)
                filters.setOptions(ranks: options.ranks, locations: options.locations)
                return try await MeowcenariesQuery.all(in: database, language: language)
            },
            matches: { [filters] reward, state in
                filters.matches(reward) && state.matchesSearch(reward.itemName)
            },
            loadErrorTitle: String(localized: "Can’t Load Meowcenaries"),
            noMatchesTitle: String(localized: "No Matching Rewards")
        ),
        context: context,
        state: listState!
    )

    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .meowcenaries,
        sections: MeowcenariesQuery.sections,
        context: context,
        errorTitle: String(localized: "Can’t Load Reward")
    ) { database, language, id throws(DatabaseError) in
        try await MeowcenariesQuery.detail(id, in: database, language: language)
    }

    var layout: DexModuleLayout {
        .masterDetail(list: listViewController, detail: detailViewController)
    }

    init(context: DexWindowContext) {
        self.context = context
        listState = ListState(filterGroups: filters.groups)
    }
}
