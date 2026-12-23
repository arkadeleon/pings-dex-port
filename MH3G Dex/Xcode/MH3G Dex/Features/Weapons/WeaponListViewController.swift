//
//  WeaponListViewController.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit
import MHDexKit

/// The Weapons list: one class's upgrade tree, flattening into a searchable/filterable table.
final class WeaponListViewController: NSViewController {
    private let navigator: Navigator
    private let state: ListState
    private let filters: WeaponFilters
    private let database: Result<Database, DatabaseError>
    private let settings: AppSettings

    let classControl = NSSegmentedControl()
    let classMenu = NSMenu()

    private var weaponType = WeaponType.greatSword
    private var tables: [WeaponType : OutlineTable<WeaponDetail>] = [:]
    private let tableContainer = NSView()
    private let emptyState = EmptyStateView()

    private var weaponsByType: [WeaponType : [WeaponDetail]] = [:]
    private var typeByID: [Int : WeaponType] = [:]
    private var ammoIndex: WeaponAmmoIndex = [:]
    private var weaponTree = WeaponTree(upgrades: [:], parents: [:])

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
            observeChanges({ MH3GSettings.shared.weaponHandicraftLevel }) { [weak self] _ in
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
        let table = OutlineTable<WeaponDetail>(
            autosaveName: "WeaponTable.\(type.rawValue)",
            columns: columns(for: type),
            id: \.weapon.id
        )
        table.outlineView.setAccessibilityLabel(type.title)
        table.onSelectionChange = { [navigator] detail in
            navigator.select(entryID: detail?.weapon.id)
        }
        table.outlineView.menuForRow = { [unowned table] row in
            let detail = (table.outlineView.item(atRow: row) as? OutlineTable<WeaponDetail>.Node)?.row
            return makeRowMenu(
                opening: detail.map { Destination(module: .weapon, entryID: $0.weapon.id) },
                copyingFrom: table.outlineView
            )
        }
        let tree = weaponTree
        table.setRows(weaponsByType[type] ?? [], children: { tree.children(of: $0.weapon.id) })
        tables[type] = table
        return table
    }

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
            columns.append(.text("SpAtk", title: String(localized: "SpAtk", table: "Dex"), width: 110, icon: {
                $0.weapon.specialAttacks.first.map { String(format: "Stat_%02d", $0.id) } ?? ""
            }, \.weapon.specialAttackText))
        }
        columns += [
            .formattedNumber("Affinity", title: String(localized: "Affinity", table: "Dex"), width: 60, value: \.weapon.affinity, text: {
                NumberText.percentOrDash($0.weapon.affinity)
            }),
            .formattedNumber("Def", title: String(localized: "Defense", table: "Dex"), width: 44, value: { Double($0.weapon.defense) }, text: {
                NumberText.signedOrDash($0.weapon.defense)
            }),
            .number("Slot", title: String(localized: "Slot", table: "Dex"), width: 40, \.weapon.slots),
        ]
        switch type {
        case .huntingHorn:
            for n in 0..<3 {
                columns.append(TableColumnSpec(
                    id: "Note\(n + 1)",
                    title: String(localized: "Note \(n + 1)"),
                    width: 24,
                    isHideable: true,
                    showsTitle: false,
                    cell: { detail in
                        detail.notes.indices.contains(n)
                            ? .icon(HornNote.iconName(detail.notes[n]), text: "", accessibilityLabel: HornNote.name(detail.notes[n]))
                            : .text("")
                    },
                    areInIncreasingOrder: nil
                ))
            }
        case .gunlance:
            columns.append(name("ShotType", String(localized: "ShotType", table: "Dex"), \.shellType))
        case .switchAxe:
            columns.append(name("Phial", String(localized: "Phial", table: "Dex"), \.phial))
        case .lightBowgun, .heavyBowgun:
            columns += [
                name("ReloadSpd", String(localized: "ReloadSpd", table: "Dex"), \.reloadSpeed),
                name("Recoil", String(localized: "Recoil", table: "Dex"), \.recoil),
                name("Steadiness", String(localized: "Steadiness", table: "Dex"), \.deviation),
            ]
        case .bow:
            columns.append(name("ArcShot", String(localized: "ArcShot", table: "Dex"), \.arcShot))
            for n in 0..<4 {
                columns.append(name("ShotType\(n + 1)", String(localized: "ShotType", table: "Dex") + " \(n + 1)", width: 80) {
                    $0.chargeShots[n]
                })
            }
        default:
            break
        }
        columns += [
            .number("ProPx", title: String(localized: "ProducePx", table: "Dex"), width: 70, \.weapon.producePrice),
            .number("LvUpPx", title: String(localized: "UpgradePx", table: "Dex"), width: 70, \.weapon.upgradePrice),
        ]
        if type.rawValue <= WeaponType.switchAxe.rawValue {
            columns.append(TableColumnSpec(
                id: "Sharpness",
                title: String(localized: "Sharpness", table: "Dex"),
                width: 96,
                cell: { .sharpness($0.sharpness(handicraft: MH3GSettings.shared.weaponHandicraftLevel)) },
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
                let weapons = try await WeaponDetailQueries.all(in: database, language: language)
                let tree = try await WeaponQueries.tree(in: database)
                let ammoIndex = try await WeaponFilterQueries.loadAmmoIndex(in: database)
                let optionNames = try await WeaponFilterQueries.loadOptionNames(in: database, language: language)
                guard let self, !Task.isCancelled else { return }
                loadError = nil
                weaponTree = tree
                weaponsByType = Dictionary(grouping: weapons, by: \.weapon.type)
                typeByID = Dictionary(uniqueKeysWithValues: weapons.map { ($0.weapon.id, $0.weapon.type) })
                self.ammoIndex = ammoIndex
                filters.setOptionNames(optionNames)
                for (type, table) in tables {
                    table.setRows(weaponsByType[type] ?? [], children: { tree.children(of: $0.weapon.id) })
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

private struct WeaponQuery: Equatable, Sendable {
    let searchText: String
    let selections: [Set<Int>]
}
