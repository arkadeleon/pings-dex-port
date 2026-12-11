//
//  AwardModuleController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/21.
//

import AppKit
import DexAppKit

/// The Awards module in one window.
final class AwardModuleController: ModuleController {
    /// Form `m` picks an award from its icons; the list adds a name search.
    let listState: ListState? = ListState()
    private let navigator: Navigator

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .award,
            table: ListTable<Award>(
                autosaveName: "AwardList",
                columns: [
                    .identifier("Number", \.id),
                    .text("Name", title: String(localized: "Award", table: "Dex"), width: 220, isHideable: false, icon: \.iconName, \.name),
                ],
                id: \.id
            ),
            load: { database, language throws(DatabaseError) in try await Award.all(in: database, language: language) },
            matches: { award, state in state.matchesSearch(award.name) || state.matchesSearch(award.description) },
            loadErrorTitle: String(localized: "Can’t Load Awards"),
            noMatchesTitle: String(localized: "No Matching Awards")
        ),
        navigator: navigator,
        state: listState!
    )
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .award, sections: [], navigator: navigator, errorTitle: String(localized: "Can’t Load Award")
    ) { database, language, id throws(DatabaseError) in
        try await Award.detail(id, in: database, language: language)
    }

    init(navigator: Navigator) {
        self.navigator = navigator
    }
}
