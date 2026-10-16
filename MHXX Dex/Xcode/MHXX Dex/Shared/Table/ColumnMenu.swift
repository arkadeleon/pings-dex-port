//
//  ColumnMenu.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// The table header's context menu, which shows and hides columns as in Finder's list view.
final class ColumnMenu: NSObject, NSMenuDelegate {
    private weak var tableView: NSTableView?
    /// Columns that must stay visible, such as the name column.
    private let fixedColumns: Set<NSUserInterfaceItemIdentifier>

    init(tableView: NSTableView, fixedColumns: Set<NSUserInterfaceItemIdentifier>) {
        self.tableView = tableView
        self.fixedColumns = fixedColumns
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        tableView.headerView?.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        guard let tableView else { return }
        for column in tableView.tableColumns where !fixedColumns.contains(column.identifier) {
            let item = NSMenuItem(title: column.title, action: #selector(toggleColumn(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = column
            item.state = column.isHidden ? .off : .on
            menu.addItem(item)
        }
    }

    @objc private func toggleColumn(_ sender: NSMenuItem) {
        guard let column = sender.representedObject as? NSTableColumn else { return }
        column.isHidden.toggle()
        // Lets a fitted table give the freed width to its first column.
        tableView?.enclosingScrollView?.tile()
    }
}
