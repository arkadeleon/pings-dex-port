//
//  ListTable.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// A multi-column table of `Row`s with Mac list behavior:
/// - header clicks sort;
/// - the header's menu hides columns;
/// - the sort and the columns' widths, order and visibility are autosaved;
/// - type-select, Copy and drag use the cells' text;
/// - rows are filtered by `isIncluded` without losing the selection.
final class ListTable<Row>: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    let tableView = DexTableView()
    let scrollView = NSScrollView()

    /// Called when the user selects a different row, with that row or `nil`.
    var onSelectionChange: ((Row?) -> Void)?

    /// Which source rows are shown. Setting it re-filters at once.
    var isIncluded: (Row) -> Bool = { _ in true } {
        didSet { refresh() }
    }

    /// The shown rows, filtered and sorted.
    private(set) var rows: [Row] = []
    /// The rows in source order, as loaded.
    private(set) var sourceRows: [Row] = []

    private let columns: [TableColumnSpec<Row>]
    private let id: (Row) -> Int
    private var columnMenu: ColumnMenu?
    /// True while the table's selection is being set in code, so it isn't reported back.
    private var isSelectingInCode = false

    /// - Parameters:
    ///   - autosaveName: Names the autosaved column layout and sort; unique per table.
    ///   - id: The row's database ID, used to keep the selection while rows change.
    init(autosaveName: String, columns: [TableColumnSpec<Row>], id: @escaping (Row) -> Int) {
        self.columns = columns
        self.id = id
        super.init()

        for spec in columns {
            let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(spec.id))
            column.title = spec.title
            column.headerCell.alignment = spec.alignment
            column.width = spec.width
            column.minWidth = spec.minWidth
            if spec.areInIncreasingOrder != nil {
                column.sortDescriptorPrototype = NSSortDescriptor(key: spec.id, ascending: true)
            }
            tableView.addTableColumn(column)
        }
        tableView.style = .fullWidth
        tableView.usesAlternatingRowBackgroundColors = true
        tableView.allowsMultipleSelection = true
        tableView.allowsColumnReordering = true
        tableView.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
        tableView.dataSource = self
        tableView.delegate = self
        tableView.setDraggingSourceOperationMask(.copy, forLocal: false)
        tableView.textForRows = { [unowned self] indexes in text(for: indexes) }

        // Restoring the autosaved layout and sort needs the columns in place first.
        tableView.autosaveName = autosaveName
        tableView.autosaveTableColumns = true

        let fixed = Set(columns.filter { !$0.isHideable }.map { NSUserInterfaceItemIdentifier($0.id) })
        columnMenu = ColumnMenu(tableView: tableView, fixedColumns: fixed)

        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = true
        scrollView.autohidesScrollers = true
    }

    /// Replaces the rows, keeping the selected row when it's still there.
    func setRows(_ newRows: [Row]) {
        sourceRows = newRows
        refresh()
    }

    /// The selected row, when exactly one is selected.
    var selectedRow: Row? {
        let index = tableView.selectedRow
        guard tableView.numberOfSelectedRows == 1, rows.indices.contains(index) else { return nil }
        return rows[index]
    }

    /// Selects the row with database ID `id` and scrolls to it, or clears the selection.
    func select(id rowID: Int?) {
        guard let rowID, let index = rows.firstIndex(where: { id($0) == rowID }) else {
            if rowID == nil, tableView.numberOfSelectedRows > 0 {
                setSelection(IndexSet())
            }
            return
        }
        if tableView.selectedRowIndexes != IndexSet(integer: index) {
            setSelection(IndexSet(integer: index))
        }
        tableView.scrollRowToVisible(index)
    }

    // MARK: Filtering and sorting

    private func refresh() {
        let selectedIDs = Set(tableView.selectedRowIndexes.compactMap { rows.indices.contains($0) ? id(rows[$0]) : nil })
        rows = sorted(sourceRows.filter(isIncluded))
        tableView.reloadData()
        setSelection(IndexSet(rows.indices.filter { selectedIDs.contains(id(rows[$0])) }))
    }

    private func sorted(_ rows: [Row]) -> [Row] {
        guard let descriptor = tableView.sortDescriptors.first,
              let spec = columns.first(where: { $0.id == descriptor.key }),
              let areInIncreasingOrder = spec.areInIncreasingOrder else { return rows }
        // Ties keep source order, so equal values stay in game order.
        return rows.enumerated().sorted { a, b in
            if areInIncreasingOrder(a.element, b.element) { return descriptor.ascending }
            if areInIncreasingOrder(b.element, a.element) { return !descriptor.ascending }
            return a.offset < b.offset
        }.map(\.element)
    }

    private func setSelection(_ indexes: IndexSet) {
        isSelectingInCode = true
        tableView.selectRowIndexes(indexes, byExtendingSelection: false)
        isSelectingInCode = false
    }

    // MARK: Text

    /// The visible columns' text for the given rows, tab-separated, one line per row.
    private func text(for indexes: IndexSet) -> String {
        let visible = tableView.tableColumns.filter { !$0.isHidden }.compactMap { column in
            columns.first { $0.id == column.identifier.rawValue }
        }
        return indexes.filter { rows.indices.contains($0) }.map { index in
            visible.map { $0.cell(rows[index]).text }.joined(separator: "\t")
        }.joined(separator: "\n")
    }

    // MARK: NSTableViewDataSource

    func numberOfRows(in tableView: NSTableView) -> Int {
        rows.count
    }

    func tableView(_ tableView: NSTableView, sortDescriptorsDidChange oldDescriptors: [NSSortDescriptor]) {
        refresh()
        if tableView.selectedRow >= 0 {
            tableView.scrollRowToVisible(tableView.selectedRow)
        }
    }

    func tableView(_ tableView: NSTableView, pasteboardWriterForRow row: Int) -> (any NSPasteboardWriting)? {
        text(for: IndexSet(integer: row)) as NSString
    }

    // MARK: NSTableViewDelegate

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard let tableColumn, let spec = columns.first(where: { $0.id == tableColumn.identifier.rawValue }) else { return nil }
        let cell: TableCellView
        switch spec.cell(rows[row]) {
        case .text(let text):
            cell = tableView.makeView(withIdentifier: TableCellView.textIdentifier, owner: nil) as? TableCellView ?? TableCellView(hasIcon: false)
            cell.textField?.stringValue = text
        case .icon(let name, let text):
            cell = tableView.makeView(withIdentifier: TableCellView.iconIdentifier, owner: nil) as? TableCellView ?? TableCellView(hasIcon: true)
            cell.imageView?.image = NSImage(named: name)
            cell.textField?.stringValue = text
        }
        cell.textField?.alignment = spec.alignment
        cell.textField?.font = spec.isMonospacedDigits ? TableCellView.digitsFont : TableCellView.textFont
        return cell
    }

    func tableView(_ tableView: NSTableView, typeSelectStringFor tableColumn: NSTableColumn?, row: Int) -> String? {
        // Type-select matches the first column (the name), whatever column was clicked.
        guard tableColumn?.identifier.rawValue == columns.first?.id else { return nil }
        return columns.first?.cell(rows[row]).text
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        guard !isSelectingInCode else { return }
        onSelectionChange?(selectedRow)
    }
}

/// A table cell with a text field, and optionally a pixel-art icon before it.
final class TableCellView: NSTableCellView {
    static let textIdentifier = NSUserInterfaceItemIdentifier("TextCell")
    static let iconIdentifier = NSUserInterfaceItemIdentifier("IconCell")
    static let textFont = NSFont.systemFont(ofSize: NSFont.systemFontSize)
    static let digitsFont = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)

    init(hasIcon: Bool) {
        super.init(frame: .zero)
        identifier = hasIcon ? Self.iconIdentifier : Self.textIdentifier

        let textField = NSTextField(labelWithString: "")
        textField.lineBreakMode = .byTruncatingTail
        textField.translatesAutoresizingMaskIntoConstraints = false
        textField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        addSubview(textField)
        self.textField = textField

        var constraints = [
            textField.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
            textField.centerYAnchor.constraint(equalTo: centerYAnchor),
        ]
        if hasIcon {
            let imageView = PixelImageView()
            imageView.translatesAutoresizingMaskIntoConstraints = false
            addSubview(imageView)
            self.imageView = imageView
            constraints += [
                imageView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
                imageView.centerYAnchor.constraint(equalTo: centerYAnchor),
                imageView.widthAnchor.constraint(equalToConstant: 16),
                imageView.heightAnchor.constraint(equalToConstant: 16),
                textField.leadingAnchor.constraint(equalTo: imageView.trailingAnchor, constant: 5),
            ]
        } else {
            constraints.append(textField.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2))
        }
        NSLayoutConstraint.activate(constraints)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
