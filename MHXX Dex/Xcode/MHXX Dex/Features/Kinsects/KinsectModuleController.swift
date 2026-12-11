//
//  KinsectModuleController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/20.
//

import AppKit
import DexAppKit

/// The Kinsects module in one window.
final class KinsectModuleController: ModuleController {
    /// Form `y` has only its tree; the list adds a name search.
    let listState: ListState? = ListState()
    private let navigator: Navigator

    /// Form `y`'s tree: its five roots and their upgrades, all expanded.
    private(set) lazy var listViewController: NSViewController = EntryTreeListViewController(
        .init(
            module: .kinsect,
            table: OutlineTable<Kinsect>(
                autosaveName: "KinsectTree",
                columns: [
                    .identifier("Number", width: 44, \.id),
                    .text("Name", title: String(localized: "Kinsect", table: "Dex"), width: 220, isHideable: false, icon: \.iconName, \.name),
                    .number("Rare", title: String(localized: "Rare", table: "Dex"), width: 44, \.rarity),
                ],
                id: \.id
            ),
            load: { database, language throws(DatabaseError) in try await Kinsect.all(in: database, language: language) },
            children: { KinsectTree.upgrades[$0.id] ?? [] },
            id: \.id,
            expandsAll: true,
            matches: { kinsect, state in state.matchesSearch(kinsect.name) },
            loadErrorTitle: String(localized: "Can’t Load Kinsects"),
            noMatchesTitle: String(localized: "No Matching Kinsects")
        ),
        navigator: navigator,
        state: listState!
    )
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .kinsect, sections: Kinsect.sections, navigator: navigator, errorTitle: String(localized: "Can’t Load Kinsect")
    ) { database, language, id throws(DatabaseError) in
        try await Kinsect.detail(id, in: database, language: language)
    }

    init(navigator: Navigator) {
        self.navigator = navigator
    }
}
