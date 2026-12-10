//
//  EntryListViewController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// A module's list of entries, such as items or monsters. It loads the rows off the main thread
/// and again when the game data language changes, filters them by the list's search and
/// filter, keeps the navigator's entry selected, and shows an empty state when nothing is
/// listed.
final class EntryListViewController<Row>: NSViewController {
    /// What sets one module's list apart.
    struct Configuration {
        let module: Module
        let table: ListTable<Row>
        /// Every row, in the game's order.
        let load: (Database, GameLanguage) async throws(DatabaseError) -> [Row]
        /// Whether a row passes the list's search and filter.
        let matches: (Row, ListState) -> Bool
        /// Shown when loading fails, such as "Can't Load Items".
        let loadErrorTitle: String
        /// Shown when the search and filter hide every row, such as "No Matching Items".
        let noMatchesTitle: String
    }

    private let configuration: Configuration
    private let navigator: Navigator
    private let state: ListState
    private let settings: AppSettings
    private var table: ListTable<Row> { configuration.table }
    private var module: Module { configuration.module }
    private let emptyState = EmptyStateView()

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

        table.tableView.setAccessibilityLabel(module.title)
        table.onSelectionChange = { [navigator, table] row in
            navigator.select(entryID: row.map(table.id))
        }
        table.tableView.menuForRow = { [unowned self] row in
            makeRowMenu(opening: Destination(module: module, entryID: table.id(table.rows[row])), copyingFrom: table.tableView)
        }
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        observationTasks = [
            observeChanges({ [settings] in settings.gameLanguage }) { [weak self] language in
                self?.load(language)
            },
            observeChanges({ [state] in
                ListQuery(searchText: state.searchText, selections: state.filterGroups.map(\.selection))
            }) { [weak self] _ in
                self?.applyQuery()
            },
            observeChanges({ [navigator] in navigator.destination }) { [weak self] destination in
                guard let self, destination.module == module else { return }
                table.select(id: destination.entryID)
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
        let load = configuration.load
        loadTask = Task { [weak self] in
            do {
                let database = try Database.game.get()
                let rows = try await load(database, language)
                guard let self, !Task.isCancelled else { return }
                loadError = nil
                table.setRows(rows)
                selectNavigatorEntry()
            } catch {
                guard let self, !Task.isCancelled else { return }
                loadError = error
                table.setRows([])
            }
            self?.updateEmptyState()
        }
    }

    private func applyQuery() {
        let matches = configuration.matches
        let state = state
        table.isIncluded = { matches($0, state) }
        // The selected entry comes back when a search that hid it is cleared.
        selectNavigatorEntry()
        updateEmptyState()
    }

    private func selectNavigatorEntry() {
        guard navigator.destination.module == module else { return }
        table.select(id: navigator.destination.entryID)
    }

    private func updateEmptyState() {
        state.shownCount = table.rows.count
        state.totalCount = table.sourceRows.count
        if let loadError {
            emptyState.title = configuration.loadErrorTitle
            emptyState.message = loadError.localizedDescription
        } else if table.rows.isEmpty, !table.sourceRows.isEmpty {
            emptyState.title = configuration.noMatchesTitle
            emptyState.message = ""
        }
        emptyState.isHidden = loadError == nil && (!table.rows.isEmpty || table.sourceRows.isEmpty)
        table.scrollView.isHidden = !emptyState.isHidden
    }
}

/// A list's search and filter selections, compared to skip re-filtering when nothing changed.
private nonisolated struct ListQuery: Equatable, Sendable {
    let searchText: String
    let selections: [Set<Int>]
}
