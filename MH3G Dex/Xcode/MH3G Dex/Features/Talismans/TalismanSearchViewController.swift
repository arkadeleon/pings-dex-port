//
//  TalismanSearchViewController.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit

/// SQL-backed search table over all 261,448 MH3G talismans in `DB_Tls` + `DB_Rnd`.
final class TalismanSearchViewController: NSViewController {
    private let navigator: Navigator
    private let database: Result<Database, DatabaseError>
    private let settings: AppSettings
    private let state: ListState
    private let filters: TalismanFilters

    private let table: ListTable<CharmTalisman>
    private let emptyState = EmptyStateView()

    private var observationTasks: [Task<Void, Never>] = []
    private var optionsTask: Task<Void, Never>?
    private var searchTask: Task<Void, Never>?
    private var loadError: (any Error)?
    private var totalMatches = 0

    init(context: DexWindowContext, state: ListState, filters: TalismanFilters) {
        self.navigator = context.navigator
        self.database = context.database
        self.settings = context.settings
        self.state = state
        self.filters = filters
        self.table = ListTable<CharmTalisman>(
            autosaveName: "TalismanList",
            columns: TalismanColumns.columns,
            id: \.id
        )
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

        table.tableView.setAccessibilityLabel(Module.talisman.title)
        table.bindLinks(to: navigator) { talisman, columnID in
            switch columnID {
            case "Charm":
                Destination(module: .item, entryID: talisman.charmID)
            case "Skill1":
                Destination(module: .skill, entryID: talisman.skill1ID)
            case "Skill2" where talisman.skill2ID > 0:
                Destination(module: .skill, entryID: talisman.skill2ID)
            default:
                nil
            }
        }
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        observationTasks = [
            observeChanges({ [settings] in settings.gameLanguage }) { [weak self] language in
                self?.loadFilterOptions(language)
            },
            observeChanges({ [settings, state, filters] in
                TalismanSearchKey(
                    language: settings.gameLanguage,
                    criteria: filters.criteria(searchText: state.searchText)
                )
            }) { [weak self] key in
                self?.runSearch(key)
            },
        ]
    }

    override func viewDidDisappear() {
        super.viewDidDisappear()
        observationTasks.forEach { $0.cancel() }
        observationTasks = []
    }

    private func loadFilterOptions(_ language: GameLanguage) {
        optionsTask?.cancel()
        let databaseResult = database
        optionsTask = Task { [weak self] in
            do {
                let database = try databaseResult.get()
                let options = try await TalismanQueries.filterOptions(in: database, language: language)
                guard let self, !Task.isCancelled else { return }
                filters.setOptions(options)
            } catch {
                // Handled by search error state.
            }
        }
    }

    private func runSearch(_ key: TalismanSearchKey) {
        searchTask?.cancel()
        let databaseResult = database
        searchTask = Task { [weak self] in
            do {
                let database = try databaseResult.get()
                let result = try await TalismanQueries.search(key.criteria, in: database, language: key.language)
                guard let self, !Task.isCancelled else { return }
                loadError = nil
                totalMatches = result.totalCount
                table.setRows(result.rows)
            } catch {
                guard let self, !Task.isCancelled else { return }
                loadError = error
                totalMatches = 0
                table.setRows([])
            }
            self?.updateEmptyState()
        }
    }

    private func updateEmptyState() {
        state.shownCount = table.rows.count
        state.totalCount = totalMatches
        if let loadError {
            emptyState.title = String(localized: "Can’t Load Talismans")
            emptyState.message = loadError.localizedDescription
        } else if table.rows.isEmpty {
            emptyState.title = String(localized: "No Matching Talismans")
            emptyState.message = ""
        }
        emptyState.isHidden = loadError == nil && !table.rows.isEmpty
        table.scrollView.isHidden = !emptyState.isHidden
    }
}

private struct TalismanSearchKey: Equatable, Sendable {
    let language: GameLanguage
    let criteria: TalismanSearchCriteria
}

enum TalismanColumns {
    static var columns: [TableColumnSpec<CharmTalisman>] {
        [
            TableColumnSpec(
                id: "Table",
                title: String(localized: "RandomTable", table: "Dex"),
                width: 68,
                alignment: .right,
                isMonospacedDigits: true,
                cell: { .text($0.tableText) },
                areInIncreasingOrder: { $0.table < $1.table }
            ),
            .number("RN", title: String(localized: "RandomOrder", table: "Dex"), width: 58, \.randomOrder),
            .text("Charm", title: String(localized: "Charm", table: "Dex"), width: 150, icon: \.charmIconName, \.charmName),
            TableColumnSpec(
                id: "Level",
                title: String(localized: "Talisman", table: "Dex"),
                width: 140,
                isHideable: false,
                cell: { .text($0.levelName) },
                areInIncreasingOrder: { $0.levelID < $1.levelID }
            ),
            .text("Skill1", title: String(localized: "SkillTreeA", table: "Dex"), width: 170, \.skill1Text),
            .text("Skill2", title: String(localized: "SkillTreeB", table: "Dex"), width: 170, \.skill2Text),
            TableColumnSpec(
                id: "Slot",
                title: String(localized: "Slot", table: "Dex"),
                width: 56,
                alignment: .center,
                isMonospacedDigits: true,
                cell: { .text($0.slotsText) },
                areInIncreasingOrder: { $0.slots < $1.slots }
            ),
        ]
    }
}
