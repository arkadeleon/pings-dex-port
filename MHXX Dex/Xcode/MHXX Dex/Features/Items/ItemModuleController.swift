//
//  ItemModuleController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit
import Observation

/// The Items module in one window.
final class ItemModuleController: ModuleController {
    let listState: ListState?
    private let catalog = ItemCatalog()
    private let rarity: FilterGroup
    private let navigator: Navigator

    private(set) lazy var listViewController: NSViewController = ItemListViewController(
        navigator: navigator, state: listState!, rarity: rarity, catalog: catalog
    )
    private(set) lazy var detailViewController: NSViewController = ItemDetailPlaceholderViewController(
        navigator: navigator, catalog: catalog
    )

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

/// The loaded items by ID, shared by the module's list and detail.
@Observable
final class ItemCatalog {
    var items: [Int: Item] = [:]
}

/// Stands in for the item detail (Phase 5): the selected item's icon and name.
final class ItemDetailPlaceholderViewController: NSViewController {
    private let navigator: Navigator
    private let catalog: ItemCatalog
    private let emptyState = EmptyStateView()

    init(navigator: Navigator, catalog: ItemCatalog) {
        self.navigator = navigator
        self.catalog = catalog
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        view = emptyState
    }

    override func viewWillLayout() {
        super.viewWillLayout()
        if let id = navigator.destination.entryID, let item = catalog.items[id] {
            emptyState.title = item.name
            emptyState.message = "\(String(localized: "Rare", table: "Dex")) \(item.rarity)"
        } else {
            emptyState.title = String(localized: "No Selection")
            emptyState.message = ""
        }
    }
}
