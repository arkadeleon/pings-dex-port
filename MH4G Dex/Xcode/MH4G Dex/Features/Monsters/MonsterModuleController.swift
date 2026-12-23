//
//  MonsterModuleController.swift
//  MH4G Dex
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit

/// The Monsters module in one window.
final class MonsterModuleController: ModuleController {
    let listState: ListState? = ListState()
    private let context: DexWindowContext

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
            load: { database, language throws(DatabaseError) in
                try await MonsterQueries.all(in: database, language: language)
            },
            matches: { monster, state in
                state.matchesSearch(monster.name)
            },
            loadErrorTitle: String(localized: "Can’t Load Monsters"),
            noMatchesTitle: String(localized: "No Matching Monsters")
        ),
        context: context,
        state: listState!
    )

    private(set) lazy var detailViewController: NSViewController = MonsterDetailViewController(context: context)

    var layout: DexModuleLayout {
        .masterDetail(list: listViewController, detail: detailViewController)
    }

    init(context: DexWindowContext) {
        self.context = context
    }
}
