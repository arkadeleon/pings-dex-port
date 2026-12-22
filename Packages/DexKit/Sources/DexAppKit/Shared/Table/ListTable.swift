//
//  ListTable.swift
//  DexAppKit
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
@MainActor
public final class ListTable<Row>: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    public let tableView = DexTableView()
    /// Encloses the table. A fitted table's scroll view is as tall as its rows and passes
    /// scrolling on to the pane around it.
    public let scrollView: NSScrollView

    /// Called when the user selects a different row, with that row or `nil`.
    public var onSelectionChange: ((Row?) -> Void)?

    /// What following a cell's link does, by row and column ID, or `nil` where the cell has
    /// no link. Linked cells show an arrow button while the pointer is over them, and if the
    /// table has no custom `onOpen`, double-clicking a row or pressing Return follows the
    /// clicked cell's link (or the row's first linked cell).
    public var linkAction: ((Row, String) -> (() -> Void)?)? {
        didSet {
            if linkAction != nil, tableView.onOpen == nil {
                usesDefaultLinkOpen = true
                tableView.onOpen = { [weak self] rowIndex in
                    self?.followFirstLink(at: rowIndex)
                }
            } else if linkAction == nil, usesDefaultLinkOpen {
                usesDefaultLinkOpen = false
                tableView.onOpen = nil
            }
        }
    }

    private var usesDefaultLinkOpen = false

    /// Binds cell links to `navigator`: linked cells show a hover arrow button, double-clicking
    /// or pressing Return opens the clicked cell's link (or the row's first link, with ⌘ opening
    /// a new tab), and right-clicking offers Open in New Tab / Open in New Window / Copy.
    public func bindLinks(
        to navigator: DexNavigator,
        destination: @escaping (Row, String) -> DexDestination?
    ) {
        usesDefaultLinkOpen = false
        linkAction = { [unowned tableView] row, columnID in
            guard let dest = destination(row, columnID) else { return nil }
            return { [navigator] in open(dest, from: tableView, navigator: navigator) }
        }
        tableView.onOpen = { [unowned self, unowned tableView] rowIndex in
            guard let dest = resolvedDestination(at: rowIndex, destination: destination) else { return }
            open(dest, from: tableView, navigator: navigator)
        }
        tableView.menuForRow = { [unowned self, unowned tableView] rowIndex in
            makeRowMenu(opening: resolvedDestination(at: rowIndex, destination: destination), copyingFrom: tableView)
        }
    }

    private func followFirstLink(at rowIndex: Int) {
        guard rows.indices.contains(rowIndex), let linkAction else { return }
        let row = rows[rowIndex]
        if tableView.clickedRow == rowIndex,
           tableView.tableColumns.indices.contains(tableView.clickedColumn) {
            let colID = tableView.tableColumns[tableView.clickedColumn].identifier.rawValue
            if let action = linkAction(row, colID) {
                action()
                return
            }
        }
        for column in tableView.tableColumns where !column.isHidden {
            if let action = linkAction(row, column.identifier.rawValue) {
                action()
                return
            }
        }
        for spec in columns.specs {
            if let action = linkAction(row, spec.id) {
                action()
                return
            }
        }
    }

    private func resolvedDestination(
        at rowIndex: Int,
        destination: (Row, String) -> DexDestination?
    ) -> DexDestination? {
        guard rows.indices.contains(rowIndex) else { return nil }
        let row = rows[rowIndex]
        if tableView.clickedRow == rowIndex,
           tableView.tableColumns.indices.contains(tableView.clickedColumn) {
            let colID = tableView.tableColumns[tableView.clickedColumn].identifier.rawValue
            if let dest = destination(row, colID) {
                return dest
            }
        }
        for column in tableView.tableColumns where !column.isHidden {
            if let dest = destination(row, column.identifier.rawValue) {
                return dest
            }
        }
        for spec in columns.specs {
            if let dest = destination(row, spec.id) {
                return dest
            }
        }
        return nil
    }

    /// Which source rows are shown. Setting it re-filters at once.
    public var isIncluded: (Row) -> Bool = { _ in true } {
        didSet { refresh() }
    }

    /// The shown rows, filtered and sorted.
    public private(set) var rows: [Row] = []
    /// The rows in source order, as loaded.
    public private(set) var sourceRows: [Row] = []

    private let columns: TableColumnSet<Row>
    /// A row's database ID.
    public let id: (Row) -> Int
    /// True while the table's selection is being set in code, so it isn't reported back.
    private var isSelectingInCode = false

    /// - Parameters:
    ///   - autosaveName: Names the autosaved column layout and sort; unique per table.
    ///   - id: The row's database ID, used to keep the selection while rows change.
    ///   - fitsRows: Sizes the table to its rows instead of scrolling, for detail panes.
    public init(autosaveName: String, columns: [TableColumnSpec<Row>], id: @escaping (Row) -> Int, fitsRows: Bool = false) {
        self.columns = TableColumnSet(columns)
        self.id = id
        let fittedScrollView = fitsRows ? FittedScrollView() : nil
        fittedScrollView?.flexibleColumn = self.columns.nameColumn.map { NSUserInterfaceItemIdentifier($0.id) }
        scrollView = fittedScrollView ?? SwipeScrollView()
        super.init()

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
        self.columns.install(in: tableView, autosaveName: autosaveName)

        scrollView.documentView = tableView
        if fitsRows {
            scrollView.borderType = .lineBorder
        } else {
            scrollView.hasVerticalScroller = true
            scrollView.hasHorizontalScroller = true
            scrollView.autohidesScrollers = true
        }
    }

    /// Replaces the rows, keeping the selected row when it's still there.
    public func setRows(_ newRows: [Row]) {
        sourceRows = newRows
        refresh()
    }

    /// The selected row, when exactly one is selected.
    public var selectedRow: Row? {
        let index = tableView.selectedRow
        guard tableView.numberOfSelectedRows == 1, rows.indices.contains(index) else { return nil }
        return rows[index]
    }

    /// Selects the row with database ID `id` and scrolls to it. Clears the selection when
    /// `id` is `nil` or isn't listed, such as an item hidden by the search.
    public func select(id rowID: Int?) {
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
    public func clearSelection() {
        setSelection(IndexSet())
    }

    // MARK: Filtering and sorting

    private func refresh() {
        let selectedIDs = Set(tableView.selectedRowIndexes.compactMap { rows.indices.contains($0) ? id(rows[$0]) : nil })
        rows = columns.sorted(sourceRows.filter(isIncluded), by: tableView.sortDescriptors) { $0 }
        tableView.reloadData()
        scrollView.invalidateIntrinsicContentSize()
        setSelection(IndexSet(rows.indices.filter { selectedIDs.contains(id(rows[$0])) }))
    }

    private func setSelection(_ indexes: IndexSet) {
        isSelectingInCode = true
        tableView.selectRowIndexes(indexes, byExtendingSelection: false)
        isSelectingInCode = false
    }

    // MARK: Text

    /// The visible columns' text for the given rows, tab-separated, one line per row.
    private func text(for indexes: IndexSet) -> String {
        columns.text(for: indexes.filter { rows.indices.contains($0) }.map { rows[$0] }, in: tableView)
    }

    // MARK: NSTableViewDataSource

    public func numberOfRows(in tableView: NSTableView) -> Int {
        rows.count
    }

    public func tableView(_ tableView: NSTableView, sortDescriptorsDidChange oldDescriptors: [NSSortDescriptor]) {
        refresh()
        if tableView.selectedRow >= 0 {
            tableView.scrollRowToVisible(tableView.selectedRow)
        }
    }

    public func tableView(_ tableView: NSTableView, pasteboardWriterForRow row: Int) -> (any NSPasteboardWriting)? {
        text(for: IndexSet(integer: row)) as NSString
    }

    // MARK: NSTableViewDelegate

    public func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        columns.makeView(for: rows[row], in: tableColumn, of: tableView, followLink: linkAction)
    }

    public func tableView(_ tableView: NSTableView, typeSelectStringFor tableColumn: NSTableColumn?, row: Int) -> String? {
        columns.typeSelectString(for: rows[row], in: tableColumn)
    }

    public func tableViewColumnDidResize(_ notification: Notification) {
        // A fitted table's name column absorbs the change, so the table keeps its width.
        if scrollView is FittedScrollView {
            scrollView.tile()
        }
    }

    public func tableViewSelectionDidChange(_ notification: Notification) {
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
public final class TableCellView: NSTableCellView {
    public static let textIdentifier = NSUserInterfaceItemIdentifier("TextCell")
    public static let iconIdentifier = NSUserInterfaceItemIdentifier("IconCell")
    private static let textFont = NSFont.systemFont(ofSize: NSFont.systemFontSize)
    private static let boldTextFont = NSFont.boldSystemFont(ofSize: NSFont.systemFontSize)
    private static let digitsFont = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
    private static let boldDigitsFont = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .bold)

    public init(hasIcon: Bool) {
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
            linkButton.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -2),
            linkButton.centerYAnchor.constraint(equalTo: centerYAnchor),
        ]
        // Without a link, the text runs to the cell's edge, so right-aligned numbers stay aligned.
        textFieldTrailing = textField.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2)
        linkButtonLeading = linkButton.leadingAnchor.constraint(equalTo: textField.trailingAnchor, constant: 4)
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

    /// The pixel-art icon, shown at its own size up to 20 pt so larger icons fit the row height.
    public var icon: NSImage? {
        get { imageView?.image }
        set {
            imageView?.image = newValue
            let raw = newValue?.size ?? NSSize(width: 16, height: 16)
            let maxSide = max(raw.width, raw.height)
            let scale = maxSide > 20 ? 20 / maxSide : 1
            iconWidth?.constant = raw.width * scale
            iconHeight?.constant = raw.height * scale
        }
    }

    /// VoiceOver label and hover tooltip for an icon-only cell (when the text field is empty).
    public var iconAccessibilityLabel: String? {
        didSet { updateIconAccessibility() }
    }

    public var isMonospacedDigits = false {
        didSet { updateText() }
    }

    /// The cell's fill, text color and weight; `nil` for a plain cell.
    public var style: TableCellStyle? {
        didSet {
            updateText()
            // Text inside a fill keeps clear of its rounded edge.
            textFieldTrailing.constant = style?.background == nil ? -2 : -5
            needsDisplay = true
        }
    }

    private var iconWidth: NSLayoutConstraint?
    private var iconHeight: NSLayoutConstraint?

    private func updateIconAccessibility() {
        let label = iconAccessibilityLabel.flatMap { $0.isEmpty ? nil : $0 }
        let isIconOnly = (textField?.stringValue.isEmpty ?? true) && label != nil
        setAccessibilityElement(isIconOnly)
        setAccessibilityRole(isIconOnly ? .staticText : .unknown)
        setAccessibilityLabel(isIconOnly ? label : nil)
        toolTip = isIconOnly ? label : nil
    }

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

    public override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard let background = style?.background else { return }
        background.nsColor.setFill()
        NSBezierPath(roundedRect: bounds.insetBy(dx: 0, dy: 1), xRadius: 4, yRadius: 4).fill()
    }

    /// Follows the cell's link; `nil` for a cell without one.
    public var followLink: (() -> Void)? {
        didSet {
            if followLink != nil {
                textFieldTrailing.isActive = false
                linkButtonLeading.isActive = true
            } else {
                linkButtonLeading.isActive = false
                textFieldTrailing.isActive = true
            }
            linkButton.setAccessibilityLabel(String(localized: "Show \(textField?.stringValue ?? "")", bundle: .module))
            updateLinkButton()
        }
    }

    private let linkButton = NSButton()
    private var textFieldTrailing: NSLayoutConstraint!
    private var linkButtonLeading: NSLayoutConstraint!
    private var isPointerInside = false {
        didSet { updateLinkButton() }
    }

    private func updateLinkButton() {
        linkButton.isHidden = followLink == nil || !isPointerInside
    }

    @objc private func linkButtonClicked(_ sender: NSButton) {
        followLink?()
    }

    public override func prepareForReuse() {
        super.prepareForReuse()
        isPointerInside = false
        iconAccessibilityLabel = nil
    }

    public override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self))
        updatePointerInside()
    }

    private func updatePointerInside() {
        guard let window, window.isKeyWindow else {
            isPointerInside = false
            return
        }
        isPointerInside = visibleRect.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil))
    }

    public override func mouseEntered(with event: NSEvent) {
        isPointerInside = true
    }

    public override func mouseExited(with event: NSEvent) {
        isPointerInside = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
