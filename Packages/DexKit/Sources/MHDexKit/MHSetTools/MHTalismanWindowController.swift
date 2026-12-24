//
//  MHTalismanWindowController.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit
import UniformTypeIdentifiers

/// Singleton window for managing the user's talismans (`Form_Dex_Asf_Tls`), opened from the Window
/// menu and shared across main windows and set tools.
public final class MHTalismanWindowController: NSWindowController, NSWindowDelegate, NSToolbarDelegate, NSToolbarItemValidation {
    public static let shared = MHTalismanWindowController()

    private let listViewController: MHTalismanListViewController

    init(store: MHTalismanStore? = nil, appContext: DexAppContext = .current) {
        listViewController = MHTalismanListViewController(
            store: store ?? .shared,
            appContext: appContext
        )
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 720, height: 440),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: true
        )
        window.title = String(localized: "My Talisman", bundle: .module)
        window.contentMinSize = NSSize(width: 580, height: 320)
        window.toolbarStyle = .unified
        window.contentViewController = listViewController
        super.init(window: window)

        window.delegate = self
        window.center()
        window.setFrameAutosaveName("MyTalismans")

        let toolbar = NSToolbar(identifier: "MyTalismans")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        window.toolbar = toolbar
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func windowWillReturnUndoManager(_ window: NSWindow) -> UndoManager? {
        listViewController.talismanUndoManager
    }

    // MARK: NSToolbarDelegate

    private static let addItem = NSToolbarItem.Identifier("AddTalisman")
    private static let editItem = NSToolbarItem.Identifier("EditTalisman")
    private static let deleteItem = NSToolbarItem.Identifier("DeleteTalisman")
    private static let importItem = NSToolbarItem.Identifier("ImportTalismans")
    private static let exportItem = NSToolbarItem.Identifier("ExportTalismans")

    public func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [Self.addItem, Self.editItem, Self.deleteItem, .flexibleSpace, Self.importItem, Self.exportItem]
    }

    public func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar)
    }

    public func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        switch itemIdentifier {
        case Self.addItem:
            makeButton(itemIdentifier, label: String(localized: "Add Talisman", bundle: .module), symbol: "plus", action: #selector(MHTalismanListViewController.addTalisman(_:)))
        case Self.editItem:
            makeButton(itemIdentifier, label: String(localized: "Edit Talisman", bundle: .module), symbol: "pencil", action: #selector(MHTalismanListViewController.editSelectedTalisman(_:)))
        case Self.deleteItem:
            makeButton(itemIdentifier, label: String(localized: "Delete", bundle: .module), symbol: "minus", action: #selector(MHTalismanListViewController.deleteSelectedTalismans(_:)))
        case Self.importItem:
            makeButton(itemIdentifier, label: String(localized: "Import CSV…", bundle: .module), symbol: "square.and.arrow.down", action: #selector(MHTalismanListViewController.importCSV(_:)))
        case Self.exportItem:
            makeButton(itemIdentifier, label: String(localized: "Export CSV…", bundle: .module), symbol: "square.and.arrow.up", action: #selector(MHTalismanListViewController.exportCSV(_:)))
        default:
            nil
        }
    }

    private func makeButton(_ id: NSToolbarItem.Identifier, label: String, symbol: String, action: Selector) -> NSToolbarItem {
        let item = NSToolbarItem(itemIdentifier: id)
        item.label = label
        item.toolTip = label
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
        item.target = listViewController
        item.action = action
        return item
    }

    public func validateToolbarItem(_ item: NSToolbarItem) -> Bool {
        listViewController.validateToolbarAction(item.action)
    }
}

/// One table row combining a saved talisman with its localized skill tree names.
private struct TalismanRow {
    let rowID: Int
    let talisman: MHTalisman
    let skillTree1Name: String
    let skillTree2Name: String?
}

/// Lists the user's talismans with sorting, editing, undo, skill-tree links and CSV import/export.
final class MHTalismanListViewController: NSViewController, NSMenuItemValidation {
    let talismanUndoManager = UndoManager()

    private let store: MHTalismanStore
    private let appContext: DexAppContext
    private let table: ListTable<TalismanRow>
    private let emptyState = EmptyStateView(
        title: String(localized: "No Talismans", bundle: .module),
        message: String(localized: "Click + to add a talisman, or import a MyTalisman.csv file.", bundle: .module)
    )

    private var skillTrees: [MHTalismanSkillTreeOption] = []
    private var skillTreeNames: [Int : String] = [:]
    private var rowIDs: [UUID : Int] = [:]
    private var nextRowID = 1
    private var loadTask: Task<Void, Never>?
    private var observationTasks: [Task<Void, Never>] = []

    init(store: MHTalismanStore, appContext: DexAppContext = .current) {
        self.store = store
        self.appContext = appContext
        let columns: [TableColumnSpec<TalismanRow>] = [
            TableColumnSpec(
                id: "Rare",
                title: String(localized: "Rare", bundle: .module),
                width: 72,
                minWidth: 56,
                isHideable: false,
                isMonospacedDigits: true,
                cell: { .icon($0.talisman.iconName, text: String($0.talisman.rarity)) },
                areInIncreasingOrder: { $0.talisman.rarity < $1.talisman.rarity }
            ),
            TableColumnSpec(
                id: "Slot",
                title: String(localized: "Slot", bundle: .module),
                width: 64,
                minWidth: 48,
                alignment: .center,
                cell: { .text(SlotsView.text($0.talisman.slots)) },
                areInIncreasingOrder: { $0.talisman.slots < $1.talisman.slots }
            ),
            .text("SkillTreeA", title: String(localized: "Skill Tree A", bundle: .module), width: 150) { $0.skillTree1Name },
            .formattedNumber(
                "PtA",
                title: String(localized: "Pt.", bundle: .module),
                width: 52,
                value: { Double($0.talisman.skillTree1Points) },
                text: { NumberText.signedOrDash($0.talisman.skillTree1Points) }
            ),
            .text("SkillTreeB", title: String(localized: "Skill Tree B", bundle: .module), width: 150) { $0.skillTree2Name ?? "–" },
            .formattedNumber(
                "PtB",
                title: String(localized: "Pt.", bundle: .module),
                width: 52,
                value: { Double($0.talisman.skillTree2ID == nil ? Int.min : $0.talisman.skillTree2Points) },
                text: { $0.talisman.skillTree2ID == nil ? "–" : NumberText.signedOrDash($0.talisman.skillTree2Points) }
            ),
        ]
        table = ListTable(autosaveName: "TalismanList", columns: columns, id: \.rowID)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        let container = NSView()
        table.scrollView.translatesAutoresizingMaskIntoConstraints = false
        emptyState.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(table.scrollView)
        container.addSubview(emptyState)
        NSLayoutConstraint.activate([
            table.scrollView.topAnchor.constraint(equalTo: container.topAnchor),
            table.scrollView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            table.scrollView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            table.scrollView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            emptyState.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            emptyState.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            emptyState.leadingAnchor.constraint(greaterThanOrEqualTo: container.leadingAnchor, constant: 24),
            emptyState.trailingAnchor.constraint(lessThanOrEqualTo: container.trailingAnchor, constant: -24),
        ])

        table.onSelectionChange = { [weak self] _ in
            self?.view.window?.toolbar?.validateVisibleItems()
        }
        table.linkAction = { [weak self] row, columnID in
            switch columnID {
            case "SkillTreeA":
                return { self?.openSkillTree(row.talisman.skillTree1ID) }
            case "SkillTreeB":
                guard let id2 = row.talisman.skillTree2ID else { return nil }
                return { self?.openSkillTree(id2) }
            default:
                return nil
            }
        }
        table.tableView.onOpen = { [weak self] rowIndex in
            guard let self, self.table.rows.indices.contains(rowIndex) else { return }
            self.presentEditor(for: self.table.rows[rowIndex].talisman)
        }
        table.tableView.onDelete = { [weak self] in
            self?.deleteTargetRows()
        }
        table.tableView.menuForRow = { [weak self] rowIndex in
            self?.contextMenu(for: rowIndex)
        }

        self.view = container
    }

    override func viewWillAppear() {
        super.viewWillAppear()
        let settings = appContext.settings
        observationTasks = [
            observeChanges({ settings.gameLanguage }) { [weak self] language in
                self?.loadSkillTrees(language: language)
            },
            observeChanges({ [store] in store.talismans }) { [weak self] _ in
                self?.reloadRows()
            },
        ]
    }

    override func viewDidDisappear() {
        super.viewDidDisappear()
        observationTasks.forEach { $0.cancel() }
        observationTasks = []
        loadTask?.cancel()
    }

    // MARK: Data

    private func loadSkillTrees(language: GameLanguage) {
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let database = try self.appContext.database.get()
                let trees = try await MHTalismanQueries.skillTreeOptions(in: database, language: language)
                guard !Task.isCancelled else { return }
                self.skillTrees = trees
                self.skillTreeNames = Dictionary(uniqueKeysWithValues: trees.map { ($0.id, $0.name) })
                self.reloadRows()
                self.view.window?.toolbar?.validateVisibleItems()
            } catch {
                guard !Task.isCancelled else { return }
                self.presentError(error)
            }
        }
    }

    private func reloadRows() {
        let rows = store.talismans.map { talisman in
            TalismanRow(
                rowID: stableRowID(for: talisman.id),
                talisman: talisman,
                skillTree1Name: skillTreeNames[talisman.skillTree1ID] ?? "#\(talisman.skillTree1ID)",
                skillTree2Name: talisman.skillTree2ID.map { skillTreeNames[$0] ?? "#\($0)" }
            )
        }
        table.setRows(rows)
        table.scrollView.isHidden = rows.isEmpty
        emptyState.isHidden = !rows.isEmpty
        view.window?.toolbar?.validateVisibleItems()
    }

    private func stableRowID(for uuid: UUID) -> Int {
        if let existing = rowIDs[uuid] {
            return existing
        }
        let id = nextRowID
        nextRowID += 1
        rowIDs[uuid] = id
        return id
    }

    // MARK: Actions

    @objc func addTalisman(_ sender: Any?) {
        presentEditor(for: nil)
    }

    @objc func editSelectedTalisman(_ sender: Any?) {
        guard let row = table.selectedRow else { return }
        presentEditor(for: row.talisman)
    }

    @objc func deleteSelectedTalismans(_ sender: Any?) {
        deleteRows(at: table.tableView.selectedRowIndexes)
    }

    @objc func delete(_ sender: Any?) {
        deleteTargetRows()
    }

    private func deleteTargetRows() {
        deleteRows(at: table.tableView.targetRows)
    }

    private func deleteRows(at indexes: IndexSet) {
        let ids = Set(indexes.compactMap { table.rows.indices.contains($0) ? table.rows[$0].talisman.id : nil })
        guard !ids.isEmpty else { return }
        store.delete(ids: ids, undoManager: talismanUndoManager)
    }

    @objc private func editFromMenu(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID,
              let talisman = store.talismans.first(where: { $0.id == id }) else { return }
        presentEditor(for: talisman)
    }

    @objc private func openSkillTreeFromMenu(_ sender: NSMenuItem) {
        openSkillTree(sender.tag)
    }

    private func presentEditor(for talisman: MHTalisman?) {
        guard !skillTrees.isEmpty else { return }
        let editor = MHTalismanEditorViewController(
            talisman: talisman,
            skillTrees: skillTrees,
            sortByName: appContext.settings.sortsFilterOptionsByName
        ) { [weak self] saved in
            guard let self else { return }
            if talisman == nil {
                self.store.add(saved, undoManager: self.talismanUndoManager)
                self.table.select(id: self.stableRowID(for: saved.id))
            } else {
                self.store.update(saved, undoManager: self.talismanUndoManager)
            }
        }
        presentAsSheet(editor)
    }

    private func openSkillTree(_ id: Int) {
        appContext.show(destination: DexDestination(moduleID: MHSetToolsConfiguration.current.skillModuleID, entryID: id))
    }

    // MARK: CSV Import & Export

    @objc func importCSV(_ sender: Any?) {
        guard let window = view.window else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.title = String(localized: "Import MyTalisman.csv", bundle: .module)
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            self?.importCSV(from: url)
        }
    }

    private func importCSV(from url: URL) {
        do {
            let text = try String(contentsOf: url, encoding: .utf8)
            let validIDs = skillTrees.isEmpty ? nil : Set(skillTrees.map(\.id))
            let imported = try MHTalismanCSV.parse(text, validSkillTreeIDs: validIDs)
            guard !imported.isEmpty else { return }

            if store.talismans.isEmpty {
                store.importTalismans(imported, replacing: false, undoManager: talismanUndoManager)
                return
            }

            let alert = NSAlert()
            alert.messageText = String(localized: "Import \(imported.count) Talismans?", bundle: .module)
            alert.informativeText = String(localized: "Choose whether to append these talismans to your current list or replace it.", bundle: .module)
            alert.addButton(withTitle: String(localized: "Append", bundle: .module))
            alert.addButton(withTitle: String(localized: "Replace", bundle: .module))
            alert.addButton(withTitle: String(localized: "Cancel", bundle: .module))
            guard let window = view.window else {
                store.importTalismans(imported, replacing: false, undoManager: talismanUndoManager)
                return
            }
            alert.beginSheetModal(for: window) { [weak self] response in
                guard let self else { return }
                switch response {
                case .alertFirstButtonReturn:
                    self.store.importTalismans(imported, replacing: false, undoManager: self.talismanUndoManager)
                case .alertSecondButtonReturn:
                    self.store.importTalismans(imported, replacing: true, undoManager: self.talismanUndoManager)
                default:
                    break
                }
            }
        } catch {
            presentError(error)
        }
    }

    @objc func exportCSV(_ sender: Any?) {
        guard let window = view.window else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "MyTalisman.csv"
        panel.title = String(localized: "Export MyTalisman.csv", bundle: .module)
        panel.beginSheetModal(for: window) { [weak self] response in
            guard let self, response == .OK, let url = panel.url else { return }
            do {
                let csv = MHTalismanCSV.format(self.store.talismans)
                try csv.write(to: url, atomically: true, encoding: .utf8)
            } catch {
                self.presentError(error)
            }
        }
    }

    // MARK: Menus & Validation

    private func contextMenu(for rowIndex: Int) -> NSMenu? {
        guard table.rows.indices.contains(rowIndex) else { return nil }
        let row = table.rows[rowIndex]
        let menu = NSMenu()

        let editItem = NSMenuItem(title: String(localized: "Edit…", bundle: .module), action: #selector(editFromMenu(_:)), keyEquivalent: "")
        editItem.target = self
        editItem.representedObject = row.talisman.id
        menu.addItem(editItem)

        let deleteItem = NSMenuItem(title: String(localized: "Delete", bundle: .module), action: #selector(delete(_:)), keyEquivalent: "")
        deleteItem.target = self
        menu.addItem(deleteItem)

        menu.addItem(.separator())

        let skill1Item = NSMenuItem(title: String(localized: "Show \(row.skillTree1Name)", bundle: .module), action: #selector(openSkillTreeFromMenu(_:)), keyEquivalent: "")
        skill1Item.target = self
        skill1Item.tag = row.talisman.skillTree1ID
        menu.addItem(skill1Item)

        if let id2 = row.talisman.skillTree2ID, let name2 = row.skillTree2Name {
            let skill2Item = NSMenuItem(title: String(localized: "Show \(name2)", bundle: .module), action: #selector(openSkillTreeFromMenu(_:)), keyEquivalent: "")
            skill2Item.target = self
            skill2Item.tag = id2
            menu.addItem(skill2Item)
        }

        menu.addItem(.separator())
        let copyItem = NSMenuItem(title: String(localized: "Copy", bundle: .module), action: #selector(NSText.copy(_:)), keyEquivalent: "")
        copyItem.target = table.tableView
        menu.addItem(copyItem)
        return menu
    }

    func validateToolbarAction(_ action: Selector?) -> Bool {
        switch action {
        case #selector(addTalisman(_:)):
            !skillTrees.isEmpty
        case #selector(editSelectedTalisman(_:)):
            !skillTrees.isEmpty && table.selectedRow != nil
        case #selector(deleteSelectedTalismans(_:)):
            table.tableView.numberOfSelectedRows > 0
        case #selector(exportCSV(_:)):
            !store.talismans.isEmpty
        default:
            true
        }
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(delete(_:)) {
            return !table.tableView.targetRows.isEmpty
        }
        return true
    }
}
