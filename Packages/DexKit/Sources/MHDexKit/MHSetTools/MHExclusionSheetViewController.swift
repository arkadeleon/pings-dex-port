//
//  MHExclusionSheetViewController.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit
import Observation

/// Sheet for managing excluded armor pieces and craftable decorations for the Armor Set Finder
/// (`Form_Dex_Asf_Excl`).
final class MHExclusionSheetViewController: NSViewController {
    private let store = MHExclusionStore.shared
    private let appContext: DexAppContext

    private enum Mode: Int {
        case armor = 0
        case decorations = 1
    }

    private var mode: Mode = .armor
    private var allArmor: [MHSetArmor] = []
    private var allDecorations: [MHSetDecoration] = []
    private var filteredArmor: [MHSetArmor] = []
    private var filteredDecorations: [MHSetDecoration] = []

    private let modeControl = NSSegmentedControl(
        labels: [String(localized: "Armor", bundle: .module), String(localized: "Decoration", bundle: .module)],
        trackingMode: .selectOne,
        target: nil,
        action: nil
    )
    private let searchField = NSSearchField()
    private let onlyExcludedCheckbox = NSButton(checkboxWithTitle: String(localized: "Excluded Only", bundle: .module), target: nil, action: nil)
    private let countLabel = NSTextField(labelWithString: "")

    private let tableScrollView = NSScrollView()
    private let tableView = NSTableView()

    private var loadTask: Task<Void, Never>?
    private var storeObserveTask: Task<Void, Never>?

    init(appContext: DexAppContext = .current) {
        self.appContext = appContext
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 560, height: 500))
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        configureUI()
        loadCatalogs()
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        storeObserveTask = observeChanges({ [store] in
            store.snapshot
        }) { [weak self] _ in
            self?.applyFilter()
        }
    }

    override func viewDidDisappear() {
        super.viewDidDisappear()
        storeObserveTask?.cancel()
        storeObserveTask = nil
        loadTask?.cancel()
        loadTask = nil
    }

    private func configureUI() {
        let titleLabel = NSTextField(labelWithString: String(localized: "Blacklist", bundle: .module))
        titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)

        countLabel.font = .systemFont(ofSize: 12)
        countLabel.textColor = .secondaryLabelColor
        countLabel.alignment = .right

        let headerRow = NSStackView(views: [titleLabel, NSView(), countLabel])
        headerRow.orientation = .horizontal
        headerRow.alignment = .centerY

        modeControl.selectedSegment = 0
        modeControl.target = self
        modeControl.action = #selector(modeChanged(_:))

        searchField.placeholderString = String(localized: "Search", bundle: .module)
        searchField.sendsSearchStringImmediately = true
        searchField.target = self
        searchField.action = #selector(filterChanged(_:))

        onlyExcludedCheckbox.target = self
        onlyExcludedCheckbox.action = #selector(filterChanged(_:))

        let filterRow = NSStackView(views: [modeControl, searchField, onlyExcludedCheckbox])
        filterRow.orientation = .horizontal
        filterRow.alignment = .centerY
        filterRow.spacing = 10

        let checkCol = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("Excluded"))
        checkCol.title = ""
        checkCol.width = 28
        checkCol.minWidth = 28
        checkCol.maxWidth = 28
        tableView.addTableColumn(checkCol)

        let nameCol = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("Name"))
        nameCol.title = String(localized: "Name", bundle: .module)
        nameCol.width = 330
        nameCol.resizingMask = .autoresizingMask
        tableView.addTableColumn(nameCol)

        let infoCol = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("Info"))
        infoCol.title = String(localized: "Details", bundle: .module)
        infoCol.width = 140
        tableView.addTableColumn(infoCol)

        tableView.rowHeight = 26
        tableView.style = .inset
        tableView.usesAlternatingRowBackgroundColors = true
        tableView.allowsMultipleSelection = true
        tableView.dataSource = self
        tableView.delegate = self
        tableView.target = self
        tableView.doubleAction = #selector(tableDoubleClicked(_:))
        tableScrollView.documentView = tableView
        tableScrollView.hasVerticalScroller = true
        tableScrollView.drawsBackground = false

        let addBtn = NSButton(title: String(localized: "Add", bundle: .module), target: self, action: #selector(excludeSelectedPressed(_:)))
        addBtn.bezelStyle = .rounded
        addBtn.controlSize = .small

        let removeBtn = NSButton(title: String(localized: "Remove", bundle: .module), target: self, action: #selector(includeSelectedPressed(_:)))
        removeBtn.bezelStyle = .rounded
        removeBtn.controlSize = .small

        let invertBtn = NSButton(title: String(localized: "Invert", bundle: .module), target: self, action: #selector(invertPressed(_:)))
        invertBtn.bezelStyle = .rounded
        invertBtn.controlSize = .small

        let clearBtn = NSButton(title: String(localized: "Clear All", bundle: .module), target: self, action: #selector(clearAllPressed(_:)))
        clearBtn.bezelStyle = .rounded
        clearBtn.controlSize = .small

        let doneBtn = NSButton(title: String(localized: "Done", bundle: .module), target: self, action: #selector(donePressed(_:)))
        doneBtn.bezelStyle = .rounded
        doneBtn.keyEquivalent = "\r"

        let footerRow = NSStackView(views: [addBtn, removeBtn, invertBtn, clearBtn, NSView(), doneBtn])
        footerRow.orientation = .horizontal
        footerRow.alignment = .centerY
        footerRow.spacing = 6

        for v in [headerRow, filterRow, tableScrollView, footerRow] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(v)
        }

        NSLayoutConstraint.activate([
            headerRow.topAnchor.constraint(equalTo: view.topAnchor, constant: 16),
            headerRow.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            headerRow.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            filterRow.topAnchor.constraint(equalTo: headerRow.bottomAnchor, constant: 12),
            filterRow.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            filterRow.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            tableScrollView.topAnchor.constraint(equalTo: filterRow.bottomAnchor, constant: 10),
            tableScrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableScrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableScrollView.bottomAnchor.constraint(equalTo: footerRow.topAnchor, constant: -12),

            footerRow.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            footerRow.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            footerRow.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -16),
        ])
    }

    private func loadCatalogs() {
        let language = appContext.settings.gameLanguage
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            guard let self else { return }
            guard case .success(let database) = self.appContext.database else { return }
            do {
                let loadedArmor = try await MHSetArmorQueries.all(in: database, language: language)
                let loadedJewels = try await MHSetDecorationQueries.all(in: database, language: language)
                guard !Task.isCancelled else { return }
                self.allArmor = loadedArmor
                // Craftable decorations only (`Price > 0`), deduplicated by itemID to match ArmorSetFinderDataset.
                var seenItemIDs: Set<Int> = []
                self.allDecorations = loadedJewels.filter { $0.price > 0 && seenItemIDs.insert($0.itemID).inserted }
                self.applyFilter()
            } catch {
                // Keep empty state on failure.
            }
        }
    }

    private func applyFilter() {
        let query = searchField.stringValue.trimmingCharacters(in: .whitespaces)
        let onlyExcluded = onlyExcludedCheckbox.state == .on

        switch mode {
        case .armor:
            filteredArmor = allArmor.filter { armor in
                if onlyExcluded && !store.excludedArmorIDs.contains(armor.id) { return false }
                if !query.isEmpty && !armor.name.localizedStandardContains(query) { return false }
                return true
            }
        case .decorations:
            filteredDecorations = allDecorations.filter { jewel in
                if onlyExcluded && !store.excludedJewelIDs.contains(jewel.id) { return false }
                if !query.isEmpty {
                    let matchesName = jewel.displayName.localizedStandardContains(query)
                    let matchesSkill = jewel.skills.contains { $0.treeName.localizedStandardContains(query) }
                    if !matchesName && !matchesSkill { return false }
                }
                return true
            }
        }

        let armorCount = store.excludedArmorIDs.count
        let jewelCount = store.excludedJewelIDs.count
        countLabel.stringValue = String(localized: "Excluded: \(armorCount) Armor · \(jewelCount) Decorations", bundle: .module)
        tableView.reloadData()
    }

    // MARK: - Actions

    @objc private func modeChanged(_ sender: NSSegmentedControl) {
        mode = Mode(rawValue: sender.selectedSegment) ?? .armor
        applyFilter()
    }

    @objc private func filterChanged(_ sender: Any?) {
        applyFilter()
    }

    @objc private func toggleRowCheckbox(_ sender: NSButton) {
        let row = sender.tag
        toggleExclusion(at: row)
    }

    @objc private func tableDoubleClicked(_ sender: Any?) {
        let row = tableView.clickedRow
        guard row >= 0 else { return }
        toggleExclusion(at: row)
    }

    private func toggleExclusion(at row: Int) {
        let undo = view.window?.undoManager
        switch mode {
        case .armor:
            guard row >= 0 && row < filteredArmor.count else { return }
            let id = filteredArmor[row].id
            if store.excludedArmorIDs.contains(id) {
                store.includeArmor([id], undoManager: undo)
            } else {
                store.excludeArmor([id], undoManager: undo)
            }
        case .decorations:
            guard row >= 0 && row < filteredDecorations.count else { return }
            let id = filteredDecorations[row].id
            if store.excludedJewelIDs.contains(id) {
                store.includeJewels([id], undoManager: undo)
            } else {
                store.excludeJewels([id], undoManager: undo)
            }
        }
    }

    private func selectedIDs() -> Set<Int> {
        let rows = tableView.selectedRowIndexes
        switch mode {
        case .armor:
            return Set(rows.compactMap { $0 < filteredArmor.count ? filteredArmor[$0].id : nil })
        case .decorations:
            return Set(rows.compactMap { $0 < filteredDecorations.count ? filteredDecorations[$0].id : nil })
        }
    }

    @objc private func excludeSelectedPressed(_ sender: Any?) {
        let ids = selectedIDs()
        guard !ids.isEmpty else { return }
        let undo = view.window?.undoManager
        switch mode {
        case .armor: store.excludeArmor(ids, undoManager: undo)
        case .decorations: store.excludeJewels(ids, undoManager: undo)
        }
    }

    @objc private func includeSelectedPressed(_ sender: Any?) {
        let ids = selectedIDs()
        guard !ids.isEmpty else { return }
        let undo = view.window?.undoManager
        switch mode {
        case .armor: store.includeArmor(ids, undoManager: undo)
        case .decorations: store.includeJewels(ids, undoManager: undo)
        }
    }

    @objc private func invertPressed(_ sender: Any?) {
        let undo = view.window?.undoManager
        switch mode {
        case .armor:
            store.invertArmor(allIDs: Set(allArmor.map(\.id)), undoManager: undo)
        case .decorations:
            store.invertJewels(allIDs: Set(allDecorations.map(\.id)), undoManager: undo)
        }
    }

    @objc private func clearAllPressed(_ sender: Any?) {
        store.clearAll(undoManager: view.window?.undoManager)
    }

    @objc private func donePressed(_ sender: Any?) {
        dismiss(nil)
    }
}

// MARK: - NSTableViewDataSource & NSTableViewDelegate

extension MHExclusionSheetViewController: NSTableViewDataSource, NSTableViewDelegate {
    func numberOfRows(in tableView: NSTableView) -> Int {
        switch mode {
        case .armor: filteredArmor.count
        case .decorations: filteredDecorations.count
        }
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard let colID = tableColumn?.identifier.rawValue else { return nil }

        if colID == "Excluded" {
            let id = NSUserInterfaceItemIdentifier("CheckCell")
            let btn = (tableView.makeView(withIdentifier: id, owner: nil) as? NSButton) ?? {
                let b = NSButton(checkboxWithTitle: "", target: self, action: #selector(toggleRowCheckbox(_:)))
                b.identifier = id
                return b
            }()
            btn.tag = row
            let isExcluded: Bool = switch mode {
            case .armor: store.excludedArmorIDs.contains(filteredArmor[row].id)
            case .decorations: store.excludedJewelIDs.contains(filteredDecorations[row].id)
            }
            btn.state = isExcluded ? .on : .off
            return btn
        }

        if colID == "Name" {
            let id = NSUserInterfaceItemIdentifier("IconNameCell")
            let cell = (tableView.makeView(withIdentifier: id, owner: nil) as? ExclusionNameCellView) ?? {
                let v = ExclusionNameCellView()
                v.identifier = id
                return v
            }()
            switch mode {
            case .armor:
                let armor = filteredArmor[row]
                cell.configure(iconName: armor.iconName, text: armor.name)
            case .decorations:
                let jewel = filteredDecorations[row]
                cell.configure(iconName: jewel.iconName, text: jewel.displayName)
            }
            return cell
        }

        let id = NSUserInterfaceItemIdentifier("InfoCell")
        let cell = (tableView.makeView(withIdentifier: id, owner: nil) as? NSTableCellView) ?? {
            let v = NSTableCellView()
            v.identifier = id
            let tf = NSTextField(labelWithString: "")
            tf.font = .systemFont(ofSize: 11)
            tf.textColor = .secondaryLabelColor
            tf.lineBreakMode = .byTruncatingTail
            tf.translatesAutoresizingMaskIntoConstraints = false
            v.addSubview(tf)
            v.textField = tf
            NSLayoutConstraint.activate([
                tf.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: 4),
                tf.trailingAnchor.constraint(equalTo: v.trailingAnchor, constant: -4),
                tf.centerYAnchor.constraint(equalTo: v.centerYAnchor),
            ])
            return v
        }()

        switch mode {
        case .armor:
            let armor = filteredArmor[row]
            cell.textField?.stringValue = "\(armor.part.title) · Rare \(armor.rarity) · \(armor.slots)s"
        case .decorations:
            let jewel = filteredDecorations[row]
            let skillsText = jewel.skills.map { "\($0.treeName) \(NumberText.signedOrDash($0.points))" }.joined(separator: ", ")
            cell.textField?.stringValue = "\(jewel.slots)s · \(skillsText)"
        }
        return cell
    }
}

private final class ExclusionNameCellView: NSTableCellView {
    private let iconView = PixelImageView()
    private let label = NSTextField(labelWithString: "")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        label.font = .systemFont(ofSize: 12)
        label.lineBreakMode = .byTruncatingTail

        let row = NSStackView(views: [iconView, label])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 6
        row.translatesAutoresizingMaskIntoConstraints = false

        addSubview(row)
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 16),
            iconView.heightAnchor.constraint(equalToConstant: 16),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            row.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(iconName: String, text: String) {
        iconView.image = NSImage(named: iconName)
        label.stringValue = text
    }
}
