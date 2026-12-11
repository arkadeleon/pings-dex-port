//
//  MonsterModuleController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit
import DexAppKit

/// The Monsters module in one window.
final class MonsterModuleController: ModuleController {
    /// Form `w` has a name search and no filters.
    let listState: ListState? = ListState()
    private let navigator: Navigator

    /// Form `w`'s list of number, icon and name.
    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .monster,
            table: ListTable<Monster>(
                autosaveName: "MonsterList",
                columns: [
                    .identifier("Number", \.id),
                    .text("Name", title: String(localized: "Monster", table: "Dex"), width: 200, isHideable: false, icon: \.iconName, \.name),
                ],
                id: \.id
            ),
            load: { database, language throws(DatabaseError) in try await Monster.all(in: database, language: language) },
            matches: { monster, state in state.matchesSearch(monster.name) },
            loadErrorTitle: String(localized: "Can’t Load Monsters"),
            noMatchesTitle: String(localized: "No Matching Monsters")
        ),
        navigator: navigator,
        state: listState!
    )
    private(set) lazy var detailViewController: NSViewController = MonsterDetailViewController(navigator: navigator)
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }

    init(navigator: Navigator) {
        self.navigator = navigator
    }
}
