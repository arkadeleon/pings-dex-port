//
//  WeaponListViewController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// The Weapons list: one class's upgrade tree, as form `t` shows it, with the grid's columns.
/// While a search or filter is on, the matching weapons are listed flat, as in the exe's grid.
///
/// The class is picked in the toolbar, and follows the selected weapon, such as one opened
/// from an item's materials.
final class WeaponListViewController: NSViewController {
    private let navigator: Navigator
    private let state: ListState
    private let filters: WeaponFilters
    private let settings: AppSettings

    /// The toolbar's class picker: the exe's 14 icon radios.
    let classControl = NSSegmentedControl()
    /// The class picker's stand-in when the toolbar overflows.
    let classMenu = NSMenu()

    private var weaponType = WeaponType.greatSword
    /// One outline per class, made on the first visit, each with its own column layout.
    private var tables: [WeaponType: OutlineTable<Weapon>] = [:]
    private let tableContainer = NSView()
    private let emptyState = EmptyStateView()

    /// The loaded weapons by class, and each weapon's class.
    private var weaponsByType: [WeaponType: [Weapon]] = [:]
    private var typeByID: [Int: WeaponType] = [:]

    private var observationTasks: [Task<Void, Never>] = []
    private var loadTask: Task<Void, Never>?
    private var loadError: (any Error)?

    init(navigator: Navigator, state: ListState, filters: WeaponFilters, settings: AppSettings = .shared) {
        self.navigator = navigator
        self.state = state
        self.filters = filters
        self.settings = settings
        super.init(nibName: nil, bundle: nil)
        makeClassPicker()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func makeClassPicker() {
        let types = WeaponType.allCases
        classControl.segmentCount = types.count
        classControl.trackingMode = .selectOne
        classControl.segmentStyle = .automatic
        classControl.target = self
        classControl.action = #selector(classControlChanged(_:))
        classControl.setAccessibilityLabel(String(localized: "Weapon Class"))
        for (index, type) in types.enumerated() {
            let image = NSImage.pixelArt(named: type.iconName)
            image?.accessibilityDescription = type.title
            classControl.setImage(image, forSegment: index)
            classControl.setToolTip(type.title, forSegment: index)
            classControl.setWidth(26, forSegment: index)

            let item = NSMenuItem(title: type.title, action: #selector(classMenuItemChosen(_:)), keyEquivalent: "")
            item.image = NSImage.pixelArt(named: type.iconName)
            item.tag = type.rawValue
            item.target = self
            classMenu.addItem(item)
        }
        updateClassPicker()
    }

    private func updateClassPicker() {
        classControl.selectedSegment = WeaponType.allCases.firstIndex(of: weaponType) ?? 0
        for item in classMenu.items {
            item.state = item.tag == weaponType.rawValue ? .on : .off
        }
    }

    override func loadView() {
        let view = NSView()
        for subview in [tableContainer, emptyState] {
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
        showTable(for: weaponType)
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        observationTasks = [
            observeChanges({ [settings] in settings.gameLanguage }) { [weak self] language in
                self?.load(language)
            },
            observeChanges({ [state, filters] in
                WeaponQuery(searchText: state.searchText, selections: filters.groups.map(\.selection))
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

    // MARK: Classes

    @objc private func classControlChanged(_ sender: NSSegmentedControl) {
        guard WeaponType.allCases.indices.contains(sender.selectedSegment) else { return }
        choose(WeaponType.allCases[sender.selectedSegment])
    }

    @objc private func classMenuItemChosen(_ sender: NSMenuItem) {
        guard let type = WeaponType(rawValue: sender.tag) else { return }
        choose(type)
    }

    /// The user picked a class: show it, with nothing selected.
    private func choose(_ type: WeaponType) {
        guard type != weaponType else { return }
        showTable(for: type)
        navigator.select(entryID: nil)
    }

    private func showTable(for type: WeaponType) {
        weaponType = type
        updateClassPicker()
        let table = table(for: type)
        tableContainer.subviews.forEach { $0.removeFromSuperview() }
        table.scrollView.frame = tableContainer.bounds
        table.scrollView.autoresizingMask = [.width, .height]
        tableContainer.addSubview(table.scrollView)
        applyQuery(to: table)
        updateEmptyState()
    }

    private func table(for type: WeaponType) -> OutlineTable<Weapon> {
        if let table = tables[type] {
            return table
        }
        let table = OutlineTable<Weapon>(autosaveName: "WeaponList.\(type.rawValue)", columns: Self.columns, id: \.id)
        table.outlineView.setAccessibilityLabel(type.title)
        table.onSelectionChange = { [navigator] weapon in
            navigator.select(entryID: weapon?.id)
        }
        table.outlineView.menuForRow = { [unowned table] row in
            let weapon = (table.outlineView.item(atRow: row) as? OutlineTable<Weapon>.Node)?.row
            return makeRowMenu(opening: weapon.map { Destination(module: .weapon, entryID: $0.id) }, copyingFrom: table.outlineView)
        }
        table.setRows(weaponsByType[type] ?? [], children: { WeaponTree.upgrades[$0.id] ?? [] })
        tables[type] = table
        return table
    }

    /// Form `t`'s grid columns, but for the class-specific ones and sharpness, which Phase 10
    /// adds per class.
    private static var columns: [TableColumnSpec<Weapon>] {
        [
            .identifier("Number", width: 50, \.id),
            .text("Name", title: String(localized: "Weapon", table: "Dex"), width: 220, isHideable: false, icon: \.iconName, \.name),
            .number("Rare", title: String(localized: "Rare", table: "Dex"), width: 44, \.rarity),
            .number("Atk", title: String(localized: "Attack", table: "Dex"), width: 54, \.attack),
            .text("SpAtk", title: String(localized: "SpAtk", table: "Dex"), width: 110, icon: { $0.specialAttacks.first.map { String(format: "Stat_%02d", $0.id) } ?? "" }, \.specialAttackText),
            .formattedNumber("Affinity", title: String(localized: "Affinity", table: "Dex"), width: 60, value: \.affinity, text: { NumberText.percentOrDash($0.affinity) }),
            .formattedNumber("Def", title: String(localized: "Defense", table: "Dex"), width: 44, value: { Double($0.defense) }, text: { NumberText.signedOrDash($0.defense) }),
            .number("Slot", title: String(localized: "Slot", table: "Dex"), width: 40, \.slots),
            .number("ProPx", title: String(localized: "ProducePx", table: "Dex"), width: 70, \.producePrice),
            .number("LvUpPx", title: String(localized: "UpgradePx", table: "Dex"), width: 70, \.upgradePrice),
        ]
    }

    // MARK: Loading and filtering

    private func load(_ language: GameLanguage) {
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            do {
                let database = try Database.game.get()
                let weapons = try await Weapon.all(in: database, language: language)
                guard let self, !Task.isCancelled else { return }
                loadError = nil
                weaponsByType = Dictionary(grouping: weapons, by: \.type)
                typeByID = Dictionary(uniqueKeysWithValues: weapons.map { ($0.id, $0.type) })
                for (type, table) in tables {
                    table.setRows(weaponsByType[type] ?? [], children: { WeaponTree.upgrades[$0.id] ?? [] })
                }
                reveal(navigator.destination)
            } catch {
                guard let self, !Task.isCancelled else { return }
                loadError = error
            }
            self?.updateEmptyState()
        }
    }

    private func applyQuery() {
        applyQuery(to: table(for: weaponType))
        // The selected weapon comes back when a search that hid it is cleared.
        if navigator.destination.module == .weapon {
            table(for: weaponType).select(id: navigator.destination.entryID)
        }
        updateEmptyState()
    }

    private func applyQuery(to table: OutlineTable<Weapon>) {
        let state = state
        let filters = filters
        let isSearching = !state.searchText.trimmingCharacters(in: .whitespaces).isEmpty
        table.setFilter(isFlat: isSearching || state.isFiltering) { weapon in
            filters.matches(weapon) && state.matchesSearch(weapon.name)
        }
    }

    /// Shows the navigator's weapon, switching to its class first.
    private func reveal(_ destination: Destination) {
        guard destination.module == .weapon else { return }
        if let id = destination.entryID, let type = typeByID[id], type != weaponType {
            showTable(for: type)
        }
        table(for: weaponType).select(id: destination.entryID)
    }

    private func updateEmptyState() {
        let table = table(for: weaponType)
        if let loadError {
            emptyState.title = String(localized: "Can’t Load Weapons")
            emptyState.message = loadError.localizedDescription
        } else if table.isEmpty, table.hasRows {
            emptyState.title = String(localized: "No Matching Weapons")
            emptyState.message = ""
        }
        emptyState.isHidden = loadError == nil && (!table.isEmpty || !table.hasRows)
        tableContainer.isHidden = !emptyState.isHidden
    }
}

/// The list's search and filter selections, compared to skip re-filtering when nothing changed.
private nonisolated struct WeaponQuery: Equatable, Sendable {
    let searchText: String
    let selections: [Set<Int>]
}
