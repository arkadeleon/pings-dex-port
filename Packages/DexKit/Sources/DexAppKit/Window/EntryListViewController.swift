//
//  EntryListViewController.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// A module's list of entries, such as items or monsters. It loads the rows off the main thread
/// and again when the game data language changes, filters them by the list's search and
/// filter, keeps the navigator's entry selected, and shows an empty state when nothing is
/// listed.
public final class EntryListViewController<Row>: NSViewController {
    /// What sets one module's list apart.
    public struct Configuration {
        public let moduleID: DexModuleID
        public let accessibilityLabel: String
        public let table: ListTable<Row>
        /// Every row, in the game's order.
        public let load: (Database, GameLanguage) async throws(DatabaseError) -> [Row]
        /// Whether a row passes the list's search and filter.
        public let matches: (Row, ListState) -> Bool
        /// Shown when loading fails, such as "Can't Load Items".
        public let loadErrorTitle: String
        /// Shown when the search and filter hide every row, such as "No Matching Items".
        public let noMatchesTitle: String

        public init(
            moduleID: DexModuleID,
            accessibilityLabel: String,
            table: ListTable<Row>,
            load: @escaping (Database, GameLanguage) async throws(DatabaseError) -> [Row],
            matches: @escaping (Row, ListState) -> Bool,
            loadErrorTitle: String,
            noMatchesTitle: String
        ) {
            self.moduleID = moduleID
            self.accessibilityLabel = accessibilityLabel
            self.table = table
            self.load = load
            self.matches = matches
            self.loadErrorTitle = loadErrorTitle
            self.noMatchesTitle = noMatchesTitle
        }
    }

    private let configuration: Configuration
    private let navigator: DexNavigator
    private let state: ListState
    private let settings: DexSettings
    private let database: Result<Database, DatabaseError>
    private let reloadTrigger: (@MainActor () -> String)?
    private var table: ListTable<Row> { configuration.table }
    private var moduleID: DexModuleID { configuration.moduleID }
    private let emptyState = EmptyStateView()

    private var observationTasks: [Task<Void, Never>] = []
    private var loadTask: Task<Void, Never>?
    private var loadError: (any Error)?

    public init(
        _ configuration: Configuration,
        navigator: DexNavigator,
        state: ListState,
        settings: DexSettings? = nil,
        database: Result<Database, DatabaseError>,
        reloadTrigger: (@MainActor () -> String)? = nil
    ) {
        self.configuration = configuration
        self.navigator = navigator
        self.state = state
        self.settings = settings ?? .shared
        self.database = database
        self.reloadTrigger = reloadTrigger
        super.init(nibName: nil, bundle: nil)
    }

    public convenience init(
        _ configuration: Configuration,
        context: DexWindowContext,
        state: ListState,
        reloadTrigger: (@MainActor () -> String)? = nil
    ) {
        self.init(
            configuration,
            navigator: context.navigator,
            state: state,
            settings: context.settings,
            database: context.database,
            reloadTrigger: reloadTrigger
        )
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func loadView() {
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

        table.tableView.setAccessibilityLabel(configuration.accessibilityLabel)
        table.onSelectionChange = { [navigator, table] row in
            navigator.select(entryID: row.map(table.id))
        }
        if table.tableView.menuForRow == nil {
            table.tableView.menuForRow = { [unowned self] row in
                makeRowMenu(opening: DexDestination(moduleID: moduleID, entryID: table.id(table.rows[row])), copyingFrom: table.tableView)
            }
        }
    }

    public override func viewWillAppear() {
        super.viewWillAppear()
        observationTasks = [
            observeChanges({ [settings, reloadTrigger] in
                ListReloadKey(language: settings.gameLanguage, extra: reloadTrigger?())
            }) { [weak self] key in
                self?.load(key.language)
            },
            observeChanges({ [state] in
                ListQuery(
                    searchText: state.searchText,
                    selections: state.filterGroups.map(\.selection),
                    ranges: state.rangeFilters.map(\.snapshot)
                )
            }) { [weak self] _ in
                self?.applyQuery()
            },
            observeChanges({ [navigator] in navigator.destination }) { [weak self] destination in
                guard let self, destination.moduleID == moduleID else { return }
                table.select(id: destination.entryID)
            },
        ]
    }

    public override func viewDidDisappear() {
        super.viewDidDisappear()
        observationTasks.forEach { $0.cancel() }
        observationTasks = []
    }

    // MARK: Loading and filtering

    private func load(_ language: GameLanguage) {
        loadTask?.cancel()
        let load = configuration.load
        let databaseResult = database
        loadTask = Task { [weak self] in
            do {
                let database = try databaseResult.get()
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
        guard navigator.destination.moduleID == moduleID else { return }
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

/// Reload key combining game data language with an optional module-specific trigger (e.g. game version).
private struct ListReloadKey: Equatable, Sendable {
    let language: GameLanguage
    let extra: String?
}

/// A list's search and filter selections, compared to skip re-filtering when nothing changed.
private struct ListQuery: Equatable, Sendable {
    let searchText: String
    let selections: [Set<Int>]
    let ranges: [RangeFilter.Snapshot]
}
