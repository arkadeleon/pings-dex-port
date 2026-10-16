//
//  ItemListViewController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// The Items list: form `d`'s grid of icon, name, rarity, carry limit and prices.
final class ItemListViewController: NSViewController {
    private let navigator: Navigator
    private let state: ListState
    private let rarity: FilterGroup
    private let catalog: ItemCatalog
    private let settings: AppSettings

    private let table = ListTable<Item>(
        autosaveName: "ItemList",
        columns: [
            .text("Name", title: String(localized: "Name", table: "Dex"), width: 180, isHideable: false, icon: \.iconName, \.name),
            .number("Rare", title: String(localized: "Rare", table: "Dex"), width: 44, \.rarity),
            .number("Carry", title: String(localized: "Carry"), width: 50, \.carryLimit),
            .number("Sell", title: String(localized: "SellPx", table: "Dex"), width: 64, \.sellPrice),
            .number("Buy", title: String(localized: "BuyPx", table: "Dex"), width: 64, \.buyPrice),
        ],
        id: \.id
    )
    private let emptyState = EmptyStateView()

    private var observationTasks: [Task<Void, Never>] = []
    private var loadTask: Task<Void, Never>?
    private var loadError: (any Error)?

    init(navigator: Navigator, state: ListState, rarity: FilterGroup, catalog: ItemCatalog, settings: AppSettings = .shared) {
        self.navigator = navigator
        self.state = state
        self.rarity = rarity
        self.catalog = catalog
        self.settings = settings
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        let view = NSView()
        for subview in [table.scrollView, emptyState] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
            NSLayoutConstraint.activate([
                subview.topAnchor.constraint(equalTo: view.topAnchor),
                subview.bottomAnchor.constraint(equalTo: view.bottomAnchor),
                subview.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                subview.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            ])
        }
        emptyState.isHidden = true
        self.view = view

        table.tableView.setAccessibilityLabel(Module.item.title)
        table.onSelectionChange = { [navigator] item in
            navigator.select(entryID: item?.id)
        }
        table.tableView.menuForRow = { [unowned self] row in contextMenu(for: row) }
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        observationTasks = [
            observeChanges({ [settings] in settings.gameLanguage }) { [weak self] language in
                self?.load(language)
            },
            observeChanges({ [state, rarity] in ItemQuery(searchText: state.searchText, rarities: rarity.selection) }) { [weak self] query in
                self?.apply(query)
            },
            observeChanges({ [navigator] in navigator.destination }) { [weak self] destination in
                guard destination.module == .item else { return }
                self?.table.select(id: destination.entryID)
            },
        ]
    }

    override func viewDidDisappear() {
        super.viewDidDisappear()
        observationTasks.forEach { $0.cancel() }
        observationTasks = []
    }

    // MARK: Loading and filtering

    private func load(_ language: GameLanguage) {
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            do {
                let database = try Database.game.get()
                let items = try await Item.all(in: database, language: language)
                guard let self, !Task.isCancelled else { return }
                loadError = nil
                catalog.items = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
                table.setRows(items)
                table.select(id: navigator.destination.module == .item ? navigator.destination.entryID : nil)
            } catch {
                guard let self, !Task.isCancelled else { return }
                loadError = error
                table.setRows([])
            }
            self?.updateEmptyState()
        }
    }

    private func apply(_ query: ItemQuery) {
        let state = state
        table.isIncluded = { item in
            query.rarities.contains(item.rarity) && state.matchesSearch(item.name)
        }
        // The selected item comes back when a search that hid it is cleared.
        if navigator.destination.module == .item {
            table.select(id: navigator.destination.entryID)
        }
        updateEmptyState()
    }

    private func updateEmptyState() {
        if let loadError {
            emptyState.title = String(localized: "Can’t Load Items")
            emptyState.message = loadError.localizedDescription
        } else if table.rows.isEmpty, !table.sourceRows.isEmpty {
            emptyState.title = String(localized: "No Matching Items")
            emptyState.message = ""
        }
        emptyState.isHidden = loadError == nil && (!table.rows.isEmpty || table.sourceRows.isEmpty)
        table.scrollView.isHidden = !emptyState.isHidden
    }

    // MARK: Context menu

    private func contextMenu(for row: Int) -> NSMenu {
        let destination = Destination(module: .item, entryID: table.rows[row].id)
        let menu = NSMenu()
        for (title, action) in [
            (String(localized: "Open in New Tab"), #selector(DexActions.openInNewTab(_:))),
            (String(localized: "Open in New Window"), #selector(DexActions.openInNewWindow(_:))),
        ] {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.representedObject = DestinationBox(destination)
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let copy = NSMenuItem(title: String(localized: "Copy"), action: #selector(DexTableView.copy(_:)), keyEquivalent: "")
        copy.target = table.tableView
        menu.addItem(copy)
        return menu
    }
}

/// The list's search and rarity filter, compared to skip re-filtering when nothing changed.
private nonisolated struct ItemQuery: Equatable, Sendable {
    let searchText: String
    let rarities: Set<Int>
}

/// A `Destination` carried by a menu item's `representedObject`.
final class DestinationBox: NSObject {
    let destination: Destination

    init(_ destination: Destination) {
        self.destination = destination
    }
}
