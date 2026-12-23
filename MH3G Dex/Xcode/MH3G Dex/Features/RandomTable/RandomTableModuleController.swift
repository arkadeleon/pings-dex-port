//
//  RandomTableModuleController.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import AppKit
import DexAppKit
import Observation

/// The Rnd Table (T1–T17) module in one window, with a toolbar picker for the charm table
/// and a Charm filter (defaulting to Enduring Charm) to keep loads fast and focused.
final class RandomTableModuleController: ModuleController {
    let listState: ListState?
    private let context: DexWindowContext
    private let selection = RandomTableSelection()
    private let charmFilter = FilterGroup(
        title: String(localized: "Charm", table: "Dex"),
        kind: .checkboxes,
        options: TalismanQueries.charmIDs.map { FilterGroup.Option(value: $0, title: "") },
        sortsByName: false
    )

    private lazy var tablePopUp: NSPopUpButton = {
        let popUp = NSPopUpButton(frame: .zero, pullsDown: false)
        popUp.target = self
        popUp.action = #selector(tableChanged(_:))
        popUp.setAccessibilityLabel(String(localized: "RandomTable", table: "Dex"))
        for table in RandomTableQueries.allTables {
            let item = NSMenuItem(title: RandomTableQueries.tableTitle(table), action: nil, keyEquivalent: "")
            item.tag = table
            popUp.menu?.addItem(item)
        }
        popUp.selectItem(withTag: selection.table)
        return popUp
    }()

    private lazy var tableMenu: NSMenu = {
        let menu = NSMenu(title: String(localized: "RandomTable", table: "Dex"))
        for table in RandomTableQueries.allTables {
            let item = NSMenuItem(title: RandomTableQueries.tableTitle(table), action: #selector(tableMenuPicked(_:)), keyEquivalent: "")
            item.tag = table
            item.target = self
            menu.addItem(item)
        }
        return menu
    }()

    private(set) lazy var listViewController: NSViewController = {
        let table = ListTable<CharmTalisman>(
            autosaveName: "RandomTableList",
            columns: RandomTableColumns.columns,
            id: \.id
        )
        table.bindLinks(to: context.navigator) { entry, columnID in
            switch columnID {
            case "Charm":
                Destination(module: .item, entryID: entry.charmID)
            case "Skill1":
                Destination(module: .skill, entryID: entry.skill1ID)
            case "Skill2" where entry.skill2ID > 0:
                Destination(module: .skill, entryID: entry.skill2ID)
            default:
                nil
            }
        }
        return EntryListViewController(
            .init(
                module: .randomTable,
                table: table,
                load: { [selection, charmFilter] database, language throws(DatabaseError) in
                    charmFilter.options = try await RandomTableQueries.charmOptions(in: database, language: language)
                    return try await RandomTableQueries.entries(
                        table: selection.table,
                        charmIDs: charmFilter.selection,
                        in: database,
                        language: language
                    )
                },
                matches: { entry, state in entry.matches { state.matchesSearch($0) } },
                loadErrorTitle: String(localized: "Can’t Load Random Table"),
                noMatchesTitle: String(localized: "No Matching Entries")
            ),
            context: context,
            state: listState!,
            reloadTrigger: { [selection, charmFilter] in
                "\(selection.table):\(charmFilter.selection.sorted().map(String.init).joined(separator: ","))"
            }
        )
    }()

    var layout: DexModuleLayout {
        .singlePane(content: listViewController, extendsUnderTitlebar: true)
    }

    var toolbarAccessory: ToolbarAccessory? {
        ToolbarAccessory(
            view: tablePopUp,
            label: String(localized: "RandomTable", table: "Dex"),
            menu: tableMenu
        )
    }

    init(context: DexWindowContext) {
        self.context = context
        // Default to Enduring Charm (42) so each normal table loads 5,400 rows in ~20 ms.
        charmFilter.selection = [42]
        let state = ListState(filterGroups: [charmFilter])
        state.onReset = { [charmFilter] in
            charmFilter.selection = [42]
        }
        listState = state
    }

    func encodeRestorableState() -> Data? {
        try? JSONEncoder().encode(selection.table)
    }

    func restoreState(from data: Data) {
        if let table = try? JSONDecoder().decode(Int.self, from: data), (1...17).contains(table) {
            selectTable(table)
        }
    }

    @objc private func tableChanged(_ sender: NSPopUpButton) {
        if let tag = sender.selectedItem?.tag, (1...17).contains(tag) {
            selectTable(tag)
        }
    }

    @objc private func tableMenuPicked(_ sender: NSMenuItem) {
        if (1...17).contains(sender.tag) {
            selectTable(sender.tag)
        }
    }

    private func selectTable(_ table: Int) {
        selection.table = table
        tablePopUp.selectItem(withTag: table)
        for item in tableMenu.items {
            item.state = item.tag == table ? .on : .off
        }
    }
}

@MainActor
@Observable
private final class RandomTableSelection {
    var table = 1
}

private enum RandomTableColumns {
    static var columns: [TableColumnSpec<CharmTalisman>] {
        [
            .number("RN", title: String(localized: "RandomOrder", table: "Dex"), width: 58, \.randomOrder),
            .number("Seed", title: String(localized: "Seed"), width: 64, \.seed),
            .text("Charm", title: String(localized: "Charm", table: "Dex"), width: 140, icon: \.charmIconName, \.charmName),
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
