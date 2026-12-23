//
//  MeownsterModuleController.swift
//  MH4G Dex
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit

/// The Meownster Hunters module in one window.
final class MeownsterModuleController: ModuleController {
    let listState: ListState?
    private let filters = MeownsterFilters()
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .meownsterHunters,
            table: ListTable<MeownsterRoute>(autosaveName: "MeownsterList", columns: MeownsterColumns.columns, id: \.id),
            load: { [filters] database, language throws(DatabaseError) in
                let options = try await MeownsterRouteQueries.filterOptions(in: database, language: language)
                filters.setOptions(ranks: options.ranks, distances: options.distances, locations: options.locations)
                return try await MeownsterRouteQueries.all(in: database, language: language)
            },
            matches: { [filters] route, state in filters.matches(route) && route.matches { state.matchesSearch($0) } },
            loadErrorTitle: String(localized: "Can’t Load Meownster Hunters"),
            noMatchesTitle: String(localized: "No Matching Routes")
        ),
        context: context,
        state: listState!
    )

    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .meownsterHunters,
        sections: MeownsterRouteQueries.sections,
        context: context,
        errorTitle: String(localized: "Can’t Load Route")
    ) { database, language, id throws(DatabaseError) in
        try await MeownsterRouteQueries.detail(id, in: database, language: language)
    }

    var layout: DexModuleLayout {
        .masterDetail(list: listViewController, detail: detailViewController)
    }

    init(context: DexWindowContext) {
        self.context = context
        listState = ListState(filterGroups: filters.groups)
    }
}

private enum MeownsterColumns {
    static var columns: [TableColumnSpec<MeownsterRoute>] {
        [
            .identifier("Number", width: 44, \.id),
            TableColumnSpec(
                id: "Rank",
                title: String(localized: "Rank"),
                width: 60,
                cell: { .text($0.rank) },
                areInIncreasingOrder: { $0.rankID < $1.rankID }
            ),
            TableColumnSpec(
                id: "Distance",
                title: String(localized: "Distance", table: "Dex"),
                width: 100,
                cell: { .text($0.distance) },
                areInIncreasingOrder: { $0.distanceID < $1.distanceID }
            ),
            .text("Location", title: String(localized: "Location", table: "Dex"), width: 130, \.location),
            TableColumnSpec(
                id: "Monster",
                title: String(localized: "Monster", table: "Dex"),
                width: 170,
                minWidth: 80,
                isHideable: false,
                cell: { route in
                    route.monsterIconName.map { .icon($0, text: route.monsterName) } ?? .text("–")
                },
                areInIncreasingOrder: { $0.displayMonsterName.localizedStandardCompare($1.displayMonsterName) == .orderedAscending }
            ),
            .formattedNumber(
                "Pct",
                title: String(localized: "Probability", table: "Dex"),
                width: 60,
                value: \.chance,
                text: { NumberText.percentOrDash($0.chance) }
            ),
        ]
    }
}
