//
//  ColumnMenu.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// The table header's context menu, which shows and hides columns as in Finder's list view.
/// Sortable tables also get Default Order, which clears the sort to show rows in the game's
/// order again, since clicking a header only switches between ascending and descending.
@MainActor
public final class ColumnMenu: NSObject, NSMenuDelegate {
    private weak var tableView: NSTableView?
    /// Columns that must stay visible, such as the name column.
    private let fixedColumns: Set<NSUserInterfaceItemIdentifier>
    /// The columns' names, for headers that show an icon instead.
    private let titles: [NSUserInterfaceItemIdentifier : String]

    public init(tableView: NSTableView, fixedColumns: Set<NSUserInterfaceItemIdentifier>, titles: [NSUserInterfaceItemIdentifier : String] = [:]) {
        self.tableView = tableView
        self.fixedColumns = fixedColumns
        self.titles = titles
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        tableView.headerView?.menu = menu
    }

    public func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        guard let tableView else { return }
        for column in tableView.tableColumns where !fixedColumns.contains(column.identifier) {
            let item = NSMenuItem(title: titles[column.identifier] ?? column.title, action: #selector(toggleColumn(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = column
            item.state = column.isHidden ? .off : .on
            menu.addItem(item)
        }
        if tableView.tableColumns.contains(where: { $0.sortDescriptorPrototype != nil }) {
            if !menu.items.isEmpty {
                menu.addItem(.separator())
            }
            let item = NSMenuItem(title: String(localized: "Default Order", bundle: .module), action: #selector(useDefaultOrder(_:)), keyEquivalent: "")
            item.target = self
            item.state = tableView.sortDescriptors.isEmpty ? .on : .off
            menu.addItem(item)
        }
    }

    @objc private func useDefaultOrder(_ sender: NSMenuItem) {
        // The data source re-sorts in `sortDescriptorsDidChange`, and the empty sort is autosaved.
        tableView?.sortDescriptors = []
    }

    @objc private func toggleColumn(_ sender: NSMenuItem) {
        guard let column = sender.representedObject as? NSTableColumn else { return }
        column.isHidden.toggle()
        // Lets a fitted table give the freed width to its name column.
        tableView?.enclosingScrollView?.tile()
    }
}
