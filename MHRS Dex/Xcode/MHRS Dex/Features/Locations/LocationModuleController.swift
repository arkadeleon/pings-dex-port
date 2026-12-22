//
//  LocationModuleController.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit

/// The Locations module in one window.
final class LocationModuleController: ModuleController {
    let listState: ListState? = ListState()
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .location,
            table: ListTable<Location>(
                autosaveName: "LocationList",
                columns: [
                    .identifier("Number", \.id),
                    .text("Name", title: String(localized: "Location", table: "Dex"), width: 200, isHideable: false, \.name),
                ],
                id: \.id
            ),
            load: { database, language throws(DatabaseError) in
                try await LocationQuery.all(in: database, language: language)
            },
            matches: { location, state in
                state.matchesSearch(location.name)
            },
            loadErrorTitle: String(localized: "Can’t Load Locations"),
            noMatchesTitle: String(localized: "No Matching Locations")
        ),
        context: context,
        state: listState!
    )

    private(set) lazy var detailViewController: NSViewController = LocationDetailViewController(context: context)

    var layout: DexModuleLayout {
        .masterDetail(list: listViewController, detail: detailViewController)
    }

    init(context: DexWindowContext) {
        self.context = context
    }
}
