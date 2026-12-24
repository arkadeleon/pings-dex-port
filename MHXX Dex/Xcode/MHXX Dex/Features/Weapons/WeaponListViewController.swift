//
//  WeaponListViewController.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit
import DexAppKit
import MHDexKit

/// The Weapons list: one class's upgrade tree, as form `t` shows it, with the grid's columns.
/// While a search or filter is on, the matching weapons are listed flat, as in the exe's grid.
///
/// The class is picked in the toolbar, and follows the selected weapon, such as one opened
/// from an item's materials.
final class WeaponListViewController: NSViewController {
    private let navigator: Navigator
    private let state: ListState
    private let filters: WeaponFilters
    private let database: Result<Database, DatabaseError>
    private let settings: AppSettings

    /// The toolbar's class picker: the exe's 14 icon radios.
    let classControl = NSSegmentedControl()
    /// The class picker's stand-in when the toolbar overflows.
    let classMenu = NSMenu()

    private var weaponType = WeaponType.greatSword
    /// One outline per class, made on the first visit, each with its own column layout.
    private var tables: [WeaponType : OutlineTable<WeaponDetail>] = [:]
    private let tableContainer = NSView()
    private let emptyState = EmptyStateView()

    /// The loaded weapons by class, each weapon's class, and the bowguns' ammo for the filter.
    private var weaponsByType: [WeaponType : [WeaponDetail]] = [:]
    private var typeByID: [Int : WeaponType] = [:]
    private var ammoIndex: WeaponAmmoIndex = [:]

    private var observationTasks: [Task<Void, Never>] = []
    private var loadTask: Task<Void, Never>?
    private var loadError: (any Error)?

    init(context: DexWindowContext, state: ListState, filters: WeaponFilters) {
        self.navigator = context.navigator
        self.database = context.database
        self.state = state
        self.filters = filters
        self.settings = context.settings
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
            observeChanges({ [state] in
                WeaponQuery(searchText: state.searchText, selections: state.filterGroups.map(\.selection))
            }) { [weak self] _ in
                self?.applyQuery()
            },
            // The sharpness column follows the Handicraft level picked in any detail pane.
            observeChanges({ MHXXSettings.shared.weaponHandicraftLevel }) { [weak self] _ in
                self?.tables.values.forEach { $0.reloadColumn(withID: "Sharpness") }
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
        view.window?.invalidateRestorableState()
    }

    // MARK: State restoration

    private struct RestorableState: Codable, Sendable {
        let weaponTypeRawValue: Int
    }

    func encodeRestorableState() -> Data? {
        try? JSONEncoder().encode(RestorableState(weaponTypeRawValue: weaponType.rawValue))
    }

    func restoreState(from data: Data) {
        guard let restored = try? JSONDecoder().decode(RestorableState.self, from: data),
              let type = WeaponType(rawValue: restored.weaponTypeRawValue) else { return }
        if isViewLoaded {
            showTable(for: type)
        } else {
            weaponType = type
            updateClassPicker()
            state.filterGroups = filters.groups(for: type)
        }
    }

    private func showTable(for type: WeaponType) {
        weaponType = type
        updateClassPicker()
        // The filter popover shows this class's groups, as form `t` shows its class's boxes.
        state.filterGroups = filters.groups(for: type)
        let table = table(for: type)
        tableContainer.subviews.forEach { $0.removeFromSuperview() }
        table.scrollView.frame = tableContainer.bounds
        table.scrollView.autoresizingMask = [.width, .height]
        tableContainer.addSubview(table.scrollView)
        applyQuery(to: table)
        updateEmptyState()
    }

    private func table(for type: WeaponType) -> OutlineTable<WeaponDetail> {
        if let table = tables[type] {
            return table
        }
        // "WeaponTable": the class columns of Phase 10 replaced Phase 8's "WeaponList" layout.
        let table = OutlineTable<WeaponDetail>(autosaveName: "WeaponTable.\(type.rawValue)", columns: columns(for: type), id: \.weapon.id)
        table.outlineView.setAccessibilityLabel(type.title)
        table.onSelectionChange = { [navigator] detail in
            navigator.select(entryID: detail?.weapon.id)
        }
        table.outlineView.menuForRow = { [unowned table] row in
            let detail = (table.outlineView.item(atRow: row) as? OutlineTable<WeaponDetail>.Node)?.row
            return makeRowMenu(opening: detail.map { Destination(module: .weapon, entryID: $0.weapon.id) }, copyingFrom: table.outlineView)
        }
        table.setRows(weaponsByType[type] ?? [], children: { WeaponTree.upgrades[$0.weapon.id] ?? [] })
        tables[type] = table
        return table
    }

    /// Form `t`'s grid columns for `type`, as its method `ᜂ` shows them per class: Sp.Atk but
    /// for bowguns, the class's own fields, and sharpness for blades.
    private func columns(for type: WeaponType) -> [TableColumnSpec<WeaponDetail>] {
        func name(_ id: String, _ title: String, width: CGFloat = 90, _ value: @escaping (WeaponDetail) -> String?) -> TableColumnSpec<WeaponDetail> {
            .text(id, title: title, width: width) { value($0) ?? "–" }
        }
        var columns: [TableColumnSpec<WeaponDetail>] = [
            .identifier("Number", width: 50, \.weapon.id),
            .text("Name", title: String(localized: "Weapon", table: "Dex"), width: 220, isHideable: false, icon: \.weapon.iconName, \.weapon.name),
            .number("Rare", title: String(localized: "Rare", table: "Dex"), width: 44, \.weapon.rarity),
            .number("Atk", title: String(localized: "Attack", table: "Dex"), width: 54, \.weapon.attack),
        ]
        if type != .lightBowgun, type != .heavyBowgun {
            columns.append(.text("SpAtk", title: String(localized: "SpAtk", table: "Dex"), width: 110, icon: { $0.weapon.specialAttacks.first.map { String(format: "Stat_%02d", $0.id) } ?? "" }, \.weapon.specialAttackText))
        }
        columns += [
            .formattedNumber("Affinity", title: String(localized: "Affinity", table: "Dex"), width: 60, value: \.weapon.affinity, text: { NumberText.percentOrDash($0.weapon.affinity) }),
            .formattedNumber("Def", title: String(localized: "Defense", table: "Dex"), width: 44, value: { Double($0.weapon.defense) }, text: { NumberText.signedOrDash($0.weapon.defense) }),
            .number("Slot", title: String(localized: "Slot", table: "Dex"), width: 40, \.weapon.slots),
        ]
        switch type {
        case .huntingHorn:
            // Three icon columns with blank headers, as the exe's note image columns.
            for n in 0..<3 {
                columns.append(TableColumnSpec(
                    id: "Note\(n + 1)", title: String(localized: "Note \(n + 1)"), width: 24, isHideable: true, showsTitle: false,
                    cell: { detail in detail.notes.indices.contains(n) ? .icon(HornNote.iconName(detail.notes[n]), text: "", accessibilityLabel: HornNote.name(detail.notes[n])) : .text("") },
                    areInIncreasingOrder: nil
                ))
            }
        case .gunlance: columns.append(name("ShotType", String(localized: "ShotType", table: "Dex"), \.shellType))
        case .switchAxe, .chargeBlade: columns.append(name("Phial", String(localized: "Phial", table: "Dex"), \.phial))
        case .insectGlaive: columns.append(name("Kinsect", String(localized: "Kinsect", table: "Dex"), \.kinsectType))
        case .lightBowgun, .heavyBowgun:
            columns += [
                name("ReloadSpd", String(localized: "ReloadSpd", table: "Dex"), \.reloadSpeed),
                name("Recoil", String(localized: "Recoil", table: "Dex"), \.recoil),
                name("Steadiness", String(localized: "Steadiness", table: "Dex"), \.deviation),
            ]
        case .bow:
            columns.append(name("ArcShot", String(localized: "ArcShot", table: "Dex"), \.arcShot))
            for n in 0..<4 {
                columns.append(name("ShotType\(n + 1)", String(localized: "ShotType", table: "Dex") + " \(n + 1)", width: 80) { $0.chargeShots[n] })
            }
        default: break
        }
        columns += [
            .number("ProPx", title: String(localized: "ProducePx", table: "Dex"), width: 70, \.weapon.producePrice),
            .number("LvUpPx", title: String(localized: "UpgradePx", table: "Dex"), width: 70, \.weapon.upgradePrice),
        ]
        if type.rawValue <= WeaponType.insectGlaive.rawValue {
            columns.append(TableColumnSpec(
                id: "Sharpness", title: String(localized: "Sharpness", table: "Dex"), width: 96,
                cell: { .sharpness($0.sharpness(handicraft: MHXXSettings.shared.weaponHandicraftLevel)) },
                areInIncreasingOrder: nil
            ))
        }
        return columns
    }

    // MARK: Loading and filtering

    private func load(_ language: GameLanguage) {
        loadTask?.cancel()
        let databaseResult = database
        loadTask = Task { [weak self] in
            do {
                let database = try databaseResult.get()
                let weapons = try await WeaponDetail.all(in: database, language: language)
                let ammoIndex = try await WeaponFilterOptionNames.loadAmmoIndex(in: database)
                let optionNames = try await WeaponFilterOptionNames.load(in: database, language: language)
                guard let self, !Task.isCancelled else { return }
                loadError = nil
                weaponsByType = Dictionary(grouping: weapons, by: \.weapon.type)
                typeByID = Dictionary(uniqueKeysWithValues: weapons.map { ($0.weapon.id, $0.weapon.type) })
                self.ammoIndex = ammoIndex
                filters.setOptionNames(optionNames)
                for (type, table) in tables {
                    table.setRows(weaponsByType[type] ?? [], children: { WeaponTree.upgrades[$0.weapon.id] ?? [] })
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
        applyQuery(to: table(for: weaponType))
        // The selected weapon comes back when a search that hid it is cleared.
        if navigator.destination.module == .weapon {
            table(for: weaponType).select(id: navigator.destination.entryID)
        }
        updateEmptyState()
    }

    private func applyQuery(to table: OutlineTable<WeaponDetail>) {
        let state = state
        let filters = filters
        let ammoIndex = ammoIndex
        let isSearching = !state.searchText.trimmingCharacters(in: .whitespaces).isEmpty
        table.setFilter(isFlat: isSearching || state.isFiltering) { detail in
            filters.matches(detail, ammo: ammoIndex) && state.matchesSearch(detail.weapon.name)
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
        state.shownCount = table.shownCount
        state.totalCount = table.totalCount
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
private struct WeaponQuery: Equatable, Sendable {
    let searchText: String
    let selections: [Set<Int>]
}
