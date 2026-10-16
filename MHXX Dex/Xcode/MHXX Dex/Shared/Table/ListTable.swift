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
    /// Encloses the table. A fitted table's scroll view is as tall as its rows and passes
    /// scrolling on to the pane around it.
    let scrollView: NSScrollView

    /// Called when the user selects a different row, with that row or `nil`.
    var onSelectionChange: ((Row?) -> Void)?

    /// What following a cell's link does, by row and column ID, or `nil` where the cell has
    /// no link. Linked cells show an arrow button while the pointer is over them.
    var linkAction: ((Row, String) -> (() -> Void)?)?

    /// Which source rows are shown. Setting it re-filters at once.
    var isIncluded: (Row) -> Bool = { _ in true } {
        didSet { refresh() }
    }

    /// The shown rows, filtered and sorted.
    private(set) var rows: [Row] = []
    /// The rows in source order, as loaded.
    private(set) var sourceRows: [Row] = []

    private let columns: [TableColumnSpec<Row>]
    /// A row's database ID.
    let id: (Row) -> Int
    /// The name column: the one that can't be hidden, or else the first. Type-select matches
    /// it, and in a fitted table it takes the spare width, wherever it sits, such as after a
    /// leading # column.
    private let nameColumn: TableColumnSpec<Row>?
    private var columnMenu: ColumnMenu?
    /// True while the table's selection is being set in code, so it isn't reported back.
    private var isSelectingInCode = false

    /// - Parameters:
    ///   - autosaveName: Names the autosaved column layout and sort; unique per table.
    ///   - id: The row's database ID, used to keep the selection while rows change.
    ///   - fitsRows: Sizes the table to its rows instead of scrolling, for detail panes.
    init(autosaveName: String, columns: [TableColumnSpec<Row>], id: @escaping (Row) -> Int, fitsRows: Bool = false) {
        self.columns = columns
        self.id = id
        nameColumn = columns.first { !$0.isHideable } ?? columns.first
        let fittedScrollView = fitsRows ? FittedScrollView() : nil
        fittedScrollView?.flexibleColumn = nameColumn.map { NSUserInterfaceItemIdentifier($0.id) }
        scrollView = fittedScrollView ?? NSScrollView()
        super.init()

        for spec in columns {
            let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(spec.id))
            column.title = spec.title
            column.headerCell.alignment = spec.alignment
            if let headerIcon = spec.headerIcon, let image = NSImage.pixelArt(named: headerIcon) {
                column.headerCell.attributedStringValue = Self.headerTitle(image, alignment: spec.alignment)
                column.headerCell.setAccessibilityLabel(spec.title)
                column.headerToolTip = spec.title
            }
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
        // A fitted table sizes its name column itself (see `FittedScrollView`).
        tableView.columnAutoresizingStyle = fitsRows ? .noColumnAutoresizing : .lastColumnOnlyAutoresizingStyle
        tableView.dataSource = self
        tableView.delegate = self
        tableView.setDraggingSourceOperationMask(.copy, forLocal: false)
        tableView.textForRows = { [unowned self] indexes in text(for: indexes) }

        // Restoring the autosaved layout and sort needs the columns in place first.
        tableView.autosaveName = autosaveName
        tableView.autosaveTableColumns = true

        let fixed = Set(columns.filter { !$0.isHideable }.map { NSUserInterfaceItemIdentifier($0.id) })
        let titles = Dictionary(uniqueKeysWithValues: columns.map { (NSUserInterfaceItemIdentifier($0.id), $0.title) })
        columnMenu = ColumnMenu(tableView: tableView, fixedColumns: fixed, titles: titles)

        scrollView.documentView = tableView
        if fitsRows {
            scrollView.borderType = .lineBorder
        } else {
            scrollView.hasVerticalScroller = true
            scrollView.hasHorizontalScroller = true
            scrollView.autohidesScrollers = true
        }
    }

    /// A header showing `image` in place of text.
    private static func headerTitle(_ image: NSImage, alignment: NSTextAlignment) -> NSAttributedString {
        let attachment = NSTextAttachment()
        attachment.image = image
        // Centered on the header's text line.
        attachment.bounds = NSRect(x: 0, y: -3, width: image.size.width, height: image.size.height)
        let title = NSMutableAttributedString(attachment: attachment)
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = alignment
        title.addAttribute(.paragraphStyle, value: paragraphStyle, range: NSRange(location: 0, length: title.length))
        return title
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

    /// Selects the row with database ID `id` and scrolls to it. Clears the selection when
    /// `id` is `nil` or isn't listed, such as an item hidden by the search.
    func select(id rowID: Int?) {
        guard let rowID, let index = rows.firstIndex(where: { id($0) == rowID }) else {
            if tableView.numberOfSelectedRows > 0 {
                setSelection(IndexSet())
            }
            return
        }
        if tableView.selectedRowIndexes != IndexSet(integer: index) {
            setSelection(IndexSet(integer: index))
        }
        tableView.scrollRowToVisible(index)
    }

    /// Deselects every row without reporting it, such as when another entry is shown.
    func clearSelection() {
        setSelection(IndexSet())
    }

    // MARK: Filtering and sorting

    private func refresh() {
        let selectedIDs = Set(tableView.selectedRowIndexes.compactMap { rows.indices.contains($0) ? id(rows[$0]) : nil })
        rows = sorted(sourceRows.filter(isIncluded))
        tableView.reloadData()
        scrollView.invalidateIntrinsicContentSize()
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
            cell.icon = NSImage(named: name)
            cell.textField?.stringValue = text
        }
        cell.textField?.alignment = spec.alignment
        cell.isMonospacedDigits = spec.isMonospacedDigits
        cell.style = spec.style?(rows[row])
        cell.followLink = linkAction?(rows[row], spec.id)
        return cell
    }

    func tableView(_ tableView: NSTableView, typeSelectStringFor tableColumn: NSTableColumn?, row: Int) -> String? {
        // Type-select matches the name column, whatever column was clicked.
        guard let nameColumn, tableColumn?.identifier.rawValue == nameColumn.id else { return nil }
        return nameColumn.cell(rows[row]).text
    }

    func tableViewColumnDidResize(_ notification: Notification) {
        // A fitted table's name column absorbs the change, so the table keeps its width.
        if scrollView is FittedScrollView {
            scrollView.tile()
        }
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        guard !isSelectingInCode else { return }
        onSelectionChange?(selectedRow)
    }
}

/// The scroll view of a fitted table: exactly as tall as the header and rows, with no
/// scrollers, so the detail pane around it does the scrolling.
private final class FittedScrollView: NSScrollView {
    /// The column that takes up the spare width; the first visible one when `nil` or hidden.
    var flexibleColumn: NSUserInterfaceItemIdentifier?

    override var intrinsicContentSize: NSSize {
        guard let tableView = documentView as? NSTableView else { return super.intrinsicContentSize }
        let rowCount = tableView.numberOfRows
        let rowsHeight = rowCount > 0 ? tableView.rect(ofRow: rowCount - 1).maxY : 0
        let headerHeight = tableView.headerView?.frame.height ?? 0
        let borderHeight: CGFloat = borderType == .noBorder ? 0 : 2
        return NSSize(width: NSView.noIntrinsicMetric, height: headerHeight + rowsHeight + borderHeight)
    }

    /// It can't scroll sideways, so the name column takes up the spare width, or gives
    /// it back when the pane narrows.
    override func tile() {
        super.tile()
        guard let tableView = documentView as? NSTableView else { return }
        // Measured from where the last column really ends, so the columns fill the table
        // exactly and the header draws no divider after the last one.
        let columns = tableView.tableColumns
        guard let flexible = columns.first(where: { $0.identifier == flexibleColumn && !$0.isHidden })
                ?? columns.first(where: { !$0.isHidden }),
              let lastIndex = columns.lastIndex(where: { !$0.isHidden }) else { return }
        let slack = contentView.bounds.width - tableView.rect(ofColumn: lastIndex).maxX
        let width = max(flexible.minWidth, flexible.width + slack)
        if abs(flexible.width - width) >= 0.5 {
            flexible.width = width
        }
    }

    override func scrollWheel(with event: NSEvent) {
        nextResponder?.scrollWheel(with: event)
    }
}

/// A table cell with a text field, and optionally a pixel-art icon before it. A linked cell
/// shows an arrow button after its text while the pointer is over it, as in Music.
final class TableCellView: NSTableCellView {
    static let textIdentifier = NSUserInterfaceItemIdentifier("TextCell")
    static let iconIdentifier = NSUserInterfaceItemIdentifier("IconCell")
    private static let textFont = NSFont.systemFont(ofSize: NSFont.systemFontSize)
    private static let boldTextFont = NSFont.boldSystemFont(ofSize: NSFont.systemFontSize)
    private static let digitsFont = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
    private static let boldDigitsFont = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .bold)

    init(hasIcon: Bool) {
        super.init(frame: .zero)
        identifier = hasIcon ? Self.iconIdentifier : Self.textIdentifier

        let textField = NSTextField(labelWithString: "")
        textField.lineBreakMode = .byTruncatingTail
        textField.translatesAutoresizingMaskIntoConstraints = false
        textField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        addSubview(textField)
        self.textField = textField

        linkButton.image = NSImage(systemSymbolName: "arrow.right.circle.fill", accessibilityDescription: nil)
        linkButton.isBordered = false
        linkButton.imagePosition = .imageOnly
        linkButton.contentTintColor = .secondaryLabelColor
        linkButton.target = self
        linkButton.action = #selector(linkButtonClicked(_:))
        linkButton.isHidden = true
        linkButton.translatesAutoresizingMaskIntoConstraints = false
        linkButton.setContentHuggingPriority(.required, for: .horizontal)
        linkButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        addSubview(linkButton)

        var constraints = [
            textField.centerYAnchor.constraint(equalTo: centerYAnchor),
            linkButton.leadingAnchor.constraint(equalTo: textField.trailingAnchor, constant: 4),
            linkButton.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -2),
            linkButton.centerYAnchor.constraint(equalTo: centerYAnchor),
        ]
        // Without a link, the text runs to the cell's edge, so right-aligned numbers stay aligned.
        textFieldTrailing = textField.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2)
        textFieldTrailing.isActive = true
        if hasIcon {
            let imageView = PixelImageView()
            imageView.translatesAutoresizingMaskIntoConstraints = false
            addSubview(imageView)
            self.imageView = imageView
            iconWidth = imageView.widthAnchor.constraint(equalToConstant: 16)
            iconHeight = imageView.heightAnchor.constraint(equalToConstant: 16)
            constraints += [
                imageView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
                imageView.centerYAnchor.constraint(equalTo: centerYAnchor),
                iconWidth!,
                iconHeight!,
                textField.leadingAnchor.constraint(equalTo: imageView.trailingAnchor, constant: 5),
            ]
        } else {
            constraints.append(textField.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2))
        }
        NSLayoutConstraint.activate(constraints)
    }

    /// The pixel-art icon, shown at its own size (16 pt, or 20 pt for monsters) so its pixels
    /// scale evenly.
    var icon: NSImage? {
        get { imageView?.image }
        set {
            imageView?.image = newValue
            let size = newValue?.size ?? NSSize(width: 16, height: 16)
            iconWidth?.constant = size.width
            iconHeight?.constant = size.height
        }
    }

    var isMonospacedDigits = false {
        didSet { updateText() }
    }

    /// The cell's fill, text color and weight; `nil` for a plain cell.
    var style: TableCellStyle? {
        didSet {
            updateText()
            // Text inside a fill keeps clear of its rounded edge.
            textFieldTrailing.constant = style?.background == nil ? -2 : -5
            needsDisplay = true
        }
    }

    private var iconWidth: NSLayoutConstraint?
    private var iconHeight: NSLayoutConstraint?

    private func updateText() {
        let isBold = style?.isBold ?? false
        textField?.font = switch (isMonospacedDigits, isBold) {
        case (false, false): Self.textFont
        case (false, true): Self.boldTextFont
        case (true, false): Self.digitsFont
        case (true, true): Self.boldDigitsFont
        }
        textField?.textColor = style?.textColor?.nsColor ?? .labelColor
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard let background = style?.background else { return }
        background.nsColor.setFill()
        NSBezierPath(roundedRect: bounds.insetBy(dx: 0, dy: 1), xRadius: 4, yRadius: 4).fill()
    }

    /// Follows the cell's link; `nil` for a cell without one.
    var followLink: (() -> Void)? {
        didSet {
            textFieldTrailing.isActive = followLink == nil
            linkButton.setAccessibilityLabel(String(localized: "Show \(textField?.stringValue ?? "")"))
            updateLinkButton()
        }
    }

    private let linkButton = NSButton()
    private var textFieldTrailing: NSLayoutConstraint!
    private var isPointerInside = false {
        didSet { updateLinkButton() }
    }

    private func updateLinkButton() {
        linkButton.isHidden = followLink == nil || !isPointerInside
    }

    @objc private func linkButtonClicked(_ sender: NSButton) {
        followLink?()
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        isPointerInside = false
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self))
    }

    override func mouseEntered(with event: NSEvent) {
        isPointerInside = true
    }

    override func mouseExited(with event: NSEvent) {
        isPointerInside = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
