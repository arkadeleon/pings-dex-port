//
//  LocationModuleController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/18.
//

import AppKit
import DexAppKit

/// The Locations module in one window.
final class LocationModuleController: ModuleController {
    /// Form `z` picks a location with radios; the list adds a name search.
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
            load: { database, language throws(DatabaseError) in try await Location.all(in: database, language: language) },
            matches: { location, state in state.matchesSearch(location.name) },
            loadErrorTitle: String(localized: "Can’t Load Locations"),
            noMatchesTitle: String(localized: "No Matching Locations")
        ),
        context: context,
        state: listState!
    )
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = LocationDetailViewController(context: context)

    init(context: DexWindowContext) {
        self.context = context
    }
}
