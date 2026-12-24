//
//  KinsectModuleController.swift
//  MHX Dex
//
//  Created by Leon Li on 2026/12/24.
//

import AppKit
import DexAppKit

/// The Kinsects module in one window.
final class KinsectModuleController: ModuleController {
    let listState: ListState? = ListState()
    private let context: DexWindowContext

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
            load: { database, language throws(DatabaseError) in try await KinsectQueries.all(in: database, language: language) },
            children: { KinsectTree.upgrades[$0.id] ?? [] },
            id: \.id,
            expandsAll: true,
            matches: { kinsect, state in state.matchesSearch(kinsect.name) },
            loadErrorTitle: String(localized: "Can’t Load Kinsects"),
            noMatchesTitle: String(localized: "No Matching Kinsects")
        ),
        context: context,
        state: listState!
    )
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .kinsect, sections: KinsectQueries.sections, context: context, errorTitle: String(localized: "Can’t Load Kinsect")
    ) { database, language, id throws(DatabaseError) in
        try await KinsectQueries.detail(id, in: database, language: language)
    }

    init(context: DexWindowContext) {
        self.context = context
    }
}
