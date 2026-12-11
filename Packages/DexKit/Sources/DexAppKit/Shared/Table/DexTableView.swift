//
//  DexTableView.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// The app's standard row commands, shared by its table and outline views: Copy, opening a
/// row with a double-click or Return, and a context menu for the clicked row.
@MainActor
public protocol RowCommands: NSTableView {
    /// The tab-separated text of the given rows, for Copy and for dragging.
    var textForRows: ((IndexSet) -> String)? { get }
    /// Opens a row: a double-click, or Return with one row selected.
    var onOpen: ((Int) -> Void)? { get }
    /// The context menu for a row.
    var menuForRow: ((Int) -> NSMenu?)? { get }
}

public extension RowCommands {
    /// The rows a command applies to: the right-clicked row when it isn't part of the
    /// selection, as in Finder, otherwise the selection.
    var targetRows: IndexSet {
        if clickedRow >= 0, !selectedRowIndexes.contains(clickedRow) {
            return IndexSet(integer: clickedRow)
        }
        return selectedRowIndexes
    }

    fileprivate func openClickedRow() {
        guard clickedRow >= 0 else { return }
        onOpen?(clickedRow)
    }

    /// Opens the selected row on Return; `false` when the key is for the table itself.
    fileprivate func handleReturn(_ event: NSEvent) -> Bool {
        let isReturn = event.keyCode == 36 || event.keyCode == 76
        guard isReturn, selectedRowIndexes.count == 1, let onOpen else { return false }
        onOpen(selectedRow)
        return true
    }

    fileprivate func copyTargetRows() {
        guard let text = textForRows?(targetRows), !text.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    fileprivate func validateCopy(_ menuItem: NSMenuItem) -> Bool {
        menuItem.action != #selector(NSText.copy(_:)) || (textForRows != nil && !targetRows.isEmpty)
    }

    fileprivate func menu(at event: NSEvent) -> Int? {
        let row = row(at: convert(event.locationInWindow, from: nil))
        return row >= 0 ? row : nil
    }
}

/// A table view with the app's row commands.
public final class DexTableView: NSTableView, RowCommands, NSMenuItemValidation {
    public var textForRows: ((IndexSet) -> String)?
    public var onOpen: ((Int) -> Void)?
    /// Deletes the target rows on Backspace/Delete or Edit ▸ Delete; `nil` for read-only tables.
    public var onDelete: (() -> Void)?
    public var menuForRow: ((Int) -> NSMenu?)?

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        target = self
        doubleAction = #selector(openClickedRow(_:))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func openClickedRow(_ sender: Any?) {
        openClickedRow()
    }

    public override func keyDown(with event: NSEvent) {
        let isDelete = event.keyCode == 51 || event.keyCode == 117
        if isDelete, let onDelete, !selectedRowIndexes.isEmpty {
            onDelete()
            return
        }
        if !handleReturn(event) {
            super.keyDown(with: event)
        }
    }

    @objc public func copy(_ sender: Any?) {
        copyTargetRows()
    }

    @objc public func delete(_ sender: Any?) {
        onDelete?()
    }

    public func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(NSText.delete(_:)) {
            return onDelete != nil && !targetRows.isEmpty
        }
        return validateCopy(menuItem)
    }

    public override func menu(for event: NSEvent) -> NSMenu? {
        guard let row = menu(at: event) else { return nil }
        // Calling super marks the clicked row, which draws its context-menu outline.
        _ = super.menu(for: event)
        return menuForRow?(row)
    }
}

/// An outline view with the app's row commands. Option-clicking a disclosure triangle expands
/// or collapses everything below it, as in Finder.
public final class DexOutlineView: NSOutlineView, RowCommands, NSMenuItemValidation {
    public var textForRows: ((IndexSet) -> String)?
    public var onOpen: ((Int) -> Void)?
    public var menuForRow: ((Int) -> NSMenu?)?

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        target = self
        doubleAction = #selector(openClickedRow(_:))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func openClickedRow(_ sender: Any?) {
        openClickedRow()
    }

    public override func keyDown(with event: NSEvent) {
        if !handleReturn(event) {
            super.keyDown(with: event)
        }
    }

    @objc public func copy(_ sender: Any?) {
        copyTargetRows()
    }

    public func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        validateCopy(menuItem)
    }

    public override func menu(for event: NSEvent) -> NSMenu? {
        guard let row = menu(at: event) else { return nil }
        _ = super.menu(for: event)
        return menuForRow?(row)
    }
}
