//
//  ItemModuleController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// The Items module in one window.
final class ItemModuleController: ModuleController {
    let listState: ListState?
    private let rarity: FilterGroup
    private let navigator: Navigator

    private(set) lazy var listViewController: NSViewController = ItemListViewController(
        navigator: navigator, state: listState!, rarity: rarity
    )
    private(set) lazy var detailViewController: NSViewController = ItemDetailViewController(navigator: navigator)

    init(navigator: Navigator) {
        self.navigator = navigator
        // Form `d` has no filters and `DB_Itm` has no item type, so rarity is the one filter.
        rarity = FilterGroup(
            title: String(localized: "Rare", table: "Dex"),
            kind: .checkboxes,
            options: Item.rarities.map { FilterGroup.Option(value: $0, title: String($0)) },
            sortsByName: false
        )
        listState = ListState(filterGroups: [rarity])
    }
}
