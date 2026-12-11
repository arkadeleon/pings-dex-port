//
//  MeownsterModuleController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/20.
//

import AppKit
import DexAppKit

/// The Meownster Hunters module in one window.
final class MeownsterModuleController: ModuleController {
    let listState: ListState?
    private let filters = MeownsterFilters()
    private let navigator: Navigator

    /// Form `b`'s grid: number, zone, target icon, rank, item, quantity and probability. Its
    /// search box matches item names.
    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .meownsterHunters,
            table: ListTable<MeownsterReward>(
                autosaveName: "MeownsterList",
                columns: [
                    .identifier("Number", width: 50, \.id),
                    // Rewards without a zone show the "---" row's text as an en dash.
                    .text("Zone", title: String(localized: "Zone", table: "Dex"), width: 90) { $0.zoneID < 1 ? "–" : $0.zone },
                    // An icon column with a blank header, as the exe's.
                    TableColumnSpec(
                        id: "Target", title: String(localized: "Target"), width: 24, minWidth: 24, showsTitle: false,
                        cell: { reward in reward.iconName.map { .icon($0, text: "", accessibilityLabel: reward.targetName) } ?? .text("") },
                        areInIncreasingOrder: { $0.icon < $1.icon }
                    ),
                    TableColumnSpec(
                        id: "Rank", title: String(localized: "Level", table: "Dex"), width: 80,
                        cell: { .text($0.rank) },
                        areInIncreasingOrder: { $0.rankID < $1.rankID }
                    ),
                    .text("Name", title: String(localized: "Item", table: "Dex"), width: 180, isHideable: false, icon: \.itemIconName, \.itemName),
                    .number("Qty", title: String(localized: "Quantity", table: "Dex"), width: 50, \.quantity),
                    .formattedNumber("Pct", title: String(localized: "Probability", table: "Dex"), width: 60,
                                     value: \.chance, text: { NumberText.percentOrDash($0.chance) }),
                ],
                id: \.id
            ),
            load: { [filters] database, language throws(DatabaseError) in
                let options = try await MeownsterFilters.options(in: database, language: language)
                filters.setOptions(zones: options.zones, ranks: options.ranks)
                return try await MeownsterReward.all(in: database, language: language)
            },
            matches: { [filters] reward, state in filters.matches(reward) && state.matchesSearch(reward.itemName) },
            loadErrorTitle: String(localized: "Can’t Load Meownster Hunters"),
            noMatchesTitle: String(localized: "No Matching Rewards")
        ),
        navigator: navigator,
        state: listState!
    )
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .meownsterHunters, sections: MeownsterReward.sections, navigator: navigator, errorTitle: String(localized: "Can’t Load Reward")
    ) { database, language, id throws(DatabaseError) in
        try await MeownsterReward.detail(id, in: database, language: language)
    }

    init(navigator: Navigator) {
        self.navigator = navigator
        listState = ListState(filterGroups: filters.groups)
    }
}
