//
//  DexTableView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// A table view with the app's standard row commands: Copy, opening a row with a double-click
/// or Return, and a context menu for the clicked row.
final class DexTableView: NSTableView, NSMenuItemValidation {
    /// The tab-separated text of the given rows, for Copy and for dragging.
    var textForRows: ((IndexSet) -> String)?
    /// Opens a row: a double-click, or Return with one row selected.
    var onOpen: ((Int) -> Void)?
    /// The context menu for a row.
    var menuForRow: ((Int) -> NSMenu?)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        target = self
        doubleAction = #selector(openClickedRow(_:))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// The rows a command applies to: the right-clicked row when it isn't part of the
    /// selection, as in Finder, otherwise the selection.
    var targetRows: IndexSet {
        if clickedRow >= 0, !selectedRowIndexes.contains(clickedRow) {
            return IndexSet(integer: clickedRow)
        }
        return selectedRowIndexes
    }

    @objc private func openClickedRow(_ sender: Any?) {
        guard clickedRow >= 0 else { return }
        onOpen?(clickedRow)
    }

    override func keyDown(with event: NSEvent) {
        let isReturn = event.keyCode == 36 || event.keyCode == 76
        if isReturn, selectedRowIndexes.count == 1, let onOpen {
            onOpen(selectedRow)
        } else {
            super.keyDown(with: event)
        }
    }

    @objc func copy(_ sender: Any?) {
        guard let text = textForRows?(targetRows), !text.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(copy(_:)) {
            return textForRows != nil && !targetRows.isEmpty
        }
        return true
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let row = row(at: convert(event.locationInWindow, from: nil))
        guard row >= 0 else { return nil }
        // Calling super marks the clicked row, which draws its context-menu outline.
        _ = super.menu(for: event)
        return menuForRow?(row)
    }
}
