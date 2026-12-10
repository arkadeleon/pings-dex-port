//
//  EntryTreeListViewController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/20.
//

import AppKit

/// A module's entries as an upgrade tree, such as kinsects. Like `EntryListViewController`, it
/// loads off the main thread and again when the game data language changes, and keeps the
/// navigator's entry selected. While a search or filter is on, the matching entries are listed
/// flat.
final class EntryTreeListViewController<Row>: NSViewController {
    struct Configuration {
        let module: Module
        let table: OutlineTable<Row>
        /// Every row, in the game's order.
        let load: (Database, GameLanguage) async throws(DatabaseError) -> [Row]
        /// The IDs of a row's children, in order.
        let children: (Row) -> [Int]
        let id: (Row) -> Int
        /// Whether the tree starts fully expanded, as form `y`'s does.
        var expandsAll = false
        /// Whether a row passes the list's search and filter.
        let matches: (Row, ListState) -> Bool
        let loadErrorTitle: String
        let noMatchesTitle: String
    }

    private let configuration: Configuration
    private let navigator: Navigator
    private let state: ListState
    private let settings: AppSettings
    private var table: OutlineTable<Row> { configuration.table }
    private let emptyState = EmptyStateView()

    private var rows: [Row] = []
    private var observationTasks: [Task<Void, Never>] = []
    private var loadTask: Task<Void, Never>?
    private var loadError: (any Error)?

    init(_ configuration: Configuration, navigator: Navigator, state: ListState, settings: AppSettings = .shared) {
        self.configuration = configuration
        self.navigator = navigator
        self.state = state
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

        let module = configuration.module
        let id = configuration.id
        table.outlineView.setAccessibilityLabel(module.title)
        table.onSelectionChange = { [navigator] row in
            navigator.select(entryID: row.map(id))
        }
        table.outlineView.menuForRow = { [unowned table] index in
            let row = (table.outlineView.item(atRow: index) as? OutlineTable<Row>.Node)?.row
            return makeRowMenu(opening: row.map { Destination(module: module, entryID: id($0)) }, copyingFrom: table.outlineView)
        }
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        observationTasks = [
            observeChanges({ [settings] in settings.gameLanguage }) { [weak self] language in
                self?.load(language)
            },
            observeChanges({ [state] in
                TreeListQuery(searchText: state.searchText, selections: state.filterGroups.map(\.selection))
            }) { [weak self] _ in
                self?.applyQuery()
            },
            observeChanges({ [navigator] in navigator.destination }) { [weak self] destination in
                self?.reveal(destination)
            },
        ]
    }

    override func viewDidDisappear() {
        super.viewDidDisappear()
        observationTasks.forEach { $0.cancel() }
        observationTasks = []
    }

    private func load(_ language: GameLanguage) {
        loadTask?.cancel()
        let load = configuration.load
        loadTask = Task { [weak self] in
            do {
                let database = try Database.game.get()
                let rows = try await load(database, language)
                guard let self, !Task.isCancelled else { return }
                loadError = nil
                let isFirstLoad = self.rows.isEmpty
                self.rows = rows
                table.setRows(rows, children: configuration.children)
                if isFirstLoad, configuration.expandsAll {
                    table.expandAll()
                }
                applyQuery()
                reveal(navigator.destination)
            } catch {
                guard let self, !Task.isCancelled else { return }
                loadError = error
            }
            self?.updateEmptyState()
        }
    }

    private func applyQuery() {
        let state = state
        let matches = configuration.matches
        let isSearching = !state.searchText.trimmingCharacters(in: .whitespaces).isEmpty
        table.setFilter(isFlat: isSearching || state.isFiltering) { matches($0, state) }
        // The selected entry comes back when a search that hid it is cleared.
        if navigator.destination.module == configuration.module {
            table.select(id: navigator.destination.entryID)
        }
        updateEmptyState()
    }

    private func reveal(_ destination: Destination) {
        guard destination.module == configuration.module else { return }
        table.select(id: destination.entryID)
    }

    private func updateEmptyState() {
        state.shownCount = table.shownCount
        state.totalCount = table.totalCount
        if let loadError {
            emptyState.title = configuration.loadErrorTitle
            emptyState.message = loadError.localizedDescription
        } else if table.isEmpty, table.hasRows {
            emptyState.title = configuration.noMatchesTitle
            emptyState.message = ""
        }
        emptyState.isHidden = loadError == nil && (!table.isEmpty || !table.hasRows)
        table.scrollView.isHidden = !emptyState.isHidden
    }
}

/// The list's search and filter selections, compared to skip re-filtering when nothing changed.
private nonisolated struct TreeListQuery: Equatable, Sendable {
    let searchText: String
    let selections: [Set<Int>]
}
