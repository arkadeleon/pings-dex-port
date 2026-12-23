//
//  HuntingFleetModuleController.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit

/// The Hunting Fleet module in one window.
final class HuntingFleetModuleController: ModuleController {
    let listState: ListState? = ListState()
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .huntingFleet,
            table: ListTable<HuntingFleetDestination>(
                autosaveName: "HuntingFleetList",
                columns: [
                    .identifier("Number", \.id),
                    .text("Name", title: String(localized: "HuntingFleet", table: "Dex"), width: 220, isHideable: false, \.name),
                ],
                id: \.id
            ),
            load: { database, language throws(DatabaseError) in
                try await HuntingFleetQueries.all(in: database, language: language)
            },
            matches: { destination, state in state.matchesSearch(destination.name) },
            loadErrorTitle: String(localized: "Can’t Load Hunting Fleet"),
            noMatchesTitle: String(localized: "No Matching Destinations")
        ),
        context: context,
        state: listState!
    )

    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .huntingFleet,
        sections: HuntingFleetQueries.sections,
        context: context,
        errorTitle: String(localized: "Can’t Load Destination")
    ) { database, language, id throws(DatabaseError) in
        try await HuntingFleetQueries.detail(id, in: database, language: language)
    }

    var layout: DexModuleLayout {
        .masterDetail(list: listViewController, detail: detailViewController)
    }

    init(context: DexWindowContext) {
        self.context = context
    }
}
