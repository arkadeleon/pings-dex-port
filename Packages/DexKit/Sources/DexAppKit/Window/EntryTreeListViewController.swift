//
//  EntryTreeListViewController.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/20.
//

import AppKit

/// A module's entries as an upgrade tree, such as kinsects or evolution trees. Like
/// `EntryListViewController`, it loads off the main thread and again when the game data
/// language changes, and keeps the navigator's entry selected. While a search or filter is on,
/// the matching entries are listed flat.
public final class EntryTreeListViewController<Row>: NSViewController {
    public struct Configuration {
        public let moduleID: DexModuleID
        public let accessibilityLabel: String
        public let table: OutlineTable<Row>
        /// Every row, in the game's order.
        public let load: (Database, GameLanguage) async throws(DatabaseError) -> [Row]
        /// The IDs of a row's children, in order.
        public let children: (Row) -> [Int]
        public let id: (Row) -> Int
        /// Whether the tree starts fully expanded.
        public var expandsAll: Bool
        /// Whether a row passes the list's search and filter.
        public let matches: (Row, ListState) -> Bool
        public let loadErrorTitle: String
        public let noMatchesTitle: String

        public init(
            moduleID: DexModuleID,
            accessibilityLabel: String,
            table: OutlineTable<Row>,
            load: @escaping (Database, GameLanguage) async throws(DatabaseError) -> [Row],
            children: @escaping (Row) -> [Int],
            id: @escaping (Row) -> Int,
            expandsAll: Bool = false,
            matches: @escaping (Row, ListState) -> Bool,
            loadErrorTitle: String,
            noMatchesTitle: String
        ) {
            self.moduleID = moduleID
            self.accessibilityLabel = accessibilityLabel
            self.table = table
            self.load = load
            self.children = children
            self.id = id
            self.expandsAll = expandsAll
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
    private var table: OutlineTable<Row> { configuration.table }
    private let emptyState = EmptyStateView()

    private var rows: [Row] = []
    private var observationTasks: [Task<Void, Never>] = []
    private var loadTask: Task<Void, Never>?
    private var loadError: (any Error)?

    public init(
        _ configuration: Configuration,
        navigator: DexNavigator,
        state: ListState,
        settings: DexSettings? = nil,
        database: Result<Database, DatabaseError>
    ) {
        self.configuration = configuration
        self.navigator = navigator
        self.state = state
        self.settings = settings ?? .shared
        self.database = database
        super.init(nibName: nil, bundle: nil)
    }

    public convenience init(
        _ configuration: Configuration,
        context: DexWindowContext,
        state: ListState
    ) {
        self.init(
            configuration,
            navigator: context.navigator,
            state: state,
            settings: context.settings,
            database: context.database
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

        let moduleID = configuration.moduleID
        let id = configuration.id
        table.outlineView.setAccessibilityLabel(configuration.accessibilityLabel)
        table.onSelectionChange = { [navigator] row in
            navigator.select(entryID: row.map(id))
        }
        table.outlineView.menuForRow = { [unowned table] index in
            let row = (table.outlineView.item(atRow: index) as? OutlineTable<Row>.Node)?.row
            return makeRowMenu(opening: row.map { DexDestination(moduleID: moduleID, entryID: id($0)) }, copyingFrom: table.outlineView)
        }
    }

    public override func viewWillAppear() {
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

    public override func viewDidDisappear() {
        super.viewDidDisappear()
        observationTasks.forEach { $0.cancel() }
        observationTasks = []
    }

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
        if navigator.destination.moduleID == configuration.moduleID {
            table.select(id: navigator.destination.entryID)
        }
        updateEmptyState()
    }

    private func reveal(_ destination: DexDestination) {
        guard destination.moduleID == configuration.moduleID else { return }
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
private struct TreeListQuery: Equatable, Sendable {
    let searchText: String
    let selections: [Set<Int>]
}
