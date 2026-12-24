//
//  OutlineTable.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// A multi-column outline of `Row`s, such as a weapon upgrade tree, with the same behavior as
/// `ListTable`: sortable, hideable, autosaved columns, type-select, Copy and drag.
///
/// Sorting orders each row's children. While `isFlat`, such as while searching, the rows that
/// pass `isIncluded` are listed without the tree, in source order or sorted.
@MainActor
public final class OutlineTable<Row>: NSObject, NSOutlineViewDataSource, NSOutlineViewDelegate {
    public let outlineView = DexOutlineView()
    public let scrollView: NSScrollView = SwipeScrollView()

    /// Called when the user selects a different row, with that row or `nil`.
    public var onSelectionChange: ((Row?) -> Void)?

    /// What following a cell's link does, by row and column ID, or `nil` where it has none.
    public var linkAction: ((Row, String) -> (() -> Void)?)?

    /// A row's database ID.
    public let id: (Row) -> Int

    /// Whether any rows are shown.
    public var isEmpty: Bool { topLevel.isEmpty }
    /// Whether rows have been loaded, even if none are shown.
    public var hasRows: Bool { !sourceNodes.isEmpty }
    /// The total number of loaded rows.
    public var totalCount: Int { sourceNodes.count }
    /// The number of rows passing the current search and filter.
    public var shownCount: Int { isFlat ? topLevel.count : sourceNodes.count }

    private let columns: TableColumnSet<Row>
    /// Every row's node, in source order.
    private var sourceNodes: [Node] = []
    private var nodesByID: [Int : Node] = [:]
    /// The rows at the top: the tree's roots, or every included row while flat.
    private var topLevel: [Node] = []
    private var isFlat = false
    private var isIncluded: (Row) -> Bool = { _ in true }
    /// The IDs of the expanded rows, kept by ID so they survive new rows and flat listing.
    private var expandedIDs: Set<Int> = []
    /// True while the selection or expansion is changed in code, so it isn't reported back.
    private var isUpdatingInCode = false

    /// A row in the outline. Items must be objects that keep their identity across reloads.
    public final class Node {
        public let row: Row
        public fileprivate(set) var children: [Node] = []
        /// The children in the current sort.
        fileprivate var sortedChildren: [Node] = []
        public fileprivate(set) weak var parent: Node?

        fileprivate init(row: Row) {
            self.row = row
        }
    }

    /// - Parameters:
    ///   - autosaveName: Names the autosaved column layout and sort; unique per outline.
    ///   - id: The row's database ID, used to keep the selection while rows change.
    public init(autosaveName: String, columns: [TableColumnSpec<Row>], id: @escaping (Row) -> Int) {
        self.columns = TableColumnSet(columns)
        self.id = id
        super.init()

        outlineView.style = .fullWidth
        outlineView.usesAlternatingRowBackgroundColors = true
        outlineView.allowsMultipleSelection = true
        outlineView.allowsColumnReordering = true
        outlineView.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
        outlineView.indentationPerLevel = 8
        outlineView.dataSource = self
        outlineView.delegate = self
        outlineView.setDraggingSourceOperationMask(.copy, forLocal: false)
        outlineView.textForRows = { [unowned self] indexes in text(for: indexes) }
        self.columns.install(in: outlineView, autosaveName: autosaveName)
        if let nameColumn = self.columns.nameColumn {
            outlineView.outlineTableColumn = outlineView.tableColumn(withIdentifier: NSUserInterfaceItemIdentifier(nameColumn.id))
        }

        scrollView.documentView = outlineView
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = true
        scrollView.autohidesScrollers = true
    }

    /// Replaces the rows, keeping the selection and what's expanded.
    /// - Parameters:
    ///   - rows: Every row, in source order.
    ///   - children: The IDs of a row's children, in order. Rows nothing lists are roots.
    public func setRows(_ rows: [Row], children: (Row) -> [Int]) {
        let nodes = rows.map(Node.init)
        nodesByID = Dictionary(nodes.map { (id($0.row), $0) }, uniquingKeysWith: { first, _ in first })
        for node in nodes {
            node.children = children(node.row).compactMap { nodesByID[$0] }
            for child in node.children {
                child.parent = node
            }
        }
        sourceNodes = nodes
        refresh()
    }

    /// Expands every row that has children.
    public func expandAll() {
        expandedIDs = Set(sourceNodes.filter { !$0.children.isEmpty }.map { id($0.row) })
        refresh()
    }

    /// Filters the rows. While `isFlat`, the rows that pass are listed without the tree;
    /// otherwise the whole tree shows.
    public func setFilter(isFlat: Bool, isIncluded: @escaping (Row) -> Bool) {
        self.isFlat = isFlat
        self.isIncluded = isIncluded
        refresh()
    }

    /// The selected row, when exactly one is selected.
    public var selectedRow: Row? {
        guard outlineView.numberOfSelectedRows == 1 else { return nil }
        return (outlineView.item(atRow: outlineView.selectedRow) as? Node)?.row
    }

    /// Redraws one column's cells, such as sharpness after the Handicraft level changes.
    public func reloadColumn(withID columnID: String) {
        let index = outlineView.column(withIdentifier: NSUserInterfaceItemIdentifier(columnID))
        guard index >= 0, outlineView.numberOfRows > 0 else { return }
        outlineView.reloadData(forRowIndexes: IndexSet(0..<outlineView.numberOfRows), columnIndexes: IndexSet(integer: index))
    }

    /// The row with database ID `id`, whether shown or not.
    public func row(withID rowID: Int) -> Row? {
        nodesByID[rowID]?.row
    }

    /// Selects the row with database ID `id`, expanding the rows above it, and scrolls to it.
    /// Clears the selection when `id` is `nil` or isn't shown, such as a row hidden by the search.
    public func select(id rowID: Int?) {
        guard let rowID, let node = nodesByID[rowID] else {
            setSelection(IndexSet())
            return
        }
        if !isFlat {
            var ancestors: [Node] = []
            var parent = node.parent
            while let ancestor = parent {
                ancestors.append(ancestor)
                parent = ancestor.parent
            }
            isUpdatingInCode = true
            for ancestor in ancestors.reversed() {
                outlineView.expandItem(ancestor)
                expandedIDs.insert(id(ancestor.row))
            }
            isUpdatingInCode = false
        }
        let index = outlineView.row(forItem: node)
        guard index >= 0 else {
            setSelection(IndexSet())
            return
        }
        if outlineView.selectedRowIndexes != IndexSet(integer: index) {
            setSelection(IndexSet(integer: index))
        }
        outlineView.scrollRowToVisible(index)
    }

    // MARK: Filtering and sorting

    private func refresh() {
        let selectedIDs = selectedNodes().map { id($0.row) }

        let sortDescriptors = outlineView.sortDescriptors
        if isFlat {
            topLevel = columns.sorted(sourceNodes.filter { isIncluded($0.row) }, by: sortDescriptors, row: \.row)
        } else {
            for node in sourceNodes {
                node.sortedChildren = columns.sorted(node.children, by: sortDescriptors, row: \.row)
            }
            topLevel = columns.sorted(sourceNodes.filter { $0.parent == nil }, by: sortDescriptors, row: \.row)
        }

        isUpdatingInCode = true
        outlineView.reloadData()
        if !isFlat {
            for node in sourceNodes where expandedIDs.contains(id(node.row)) && node.parent == nil {
                expand(node)
            }
        }
        isUpdatingInCode = false
        let rows = selectedIDs.compactMap { nodesByID[$0] }.map { outlineView.row(forItem: $0) }.filter { $0 >= 0 }
        setSelection(IndexSet(rows))
    }

    /// Expands `node`, then its expanded descendants.
    private func expand(_ node: Node) {
        outlineView.expandItem(node)
        for child in node.children where expandedIDs.contains(id(child.row)) {
            expand(child)
        }
    }

    private func selectedNodes() -> [Node] {
        outlineView.selectedRowIndexes.compactMap { outlineView.item(atRow: $0) as? Node }
    }

    private func setSelection(_ indexes: IndexSet) {
        guard outlineView.selectedRowIndexes != indexes else { return }
        isUpdatingInCode = true
        outlineView.selectRowIndexes(indexes, byExtendingSelection: false)
        isUpdatingInCode = false
    }

    private func text(for indexes: IndexSet) -> String {
        columns.text(for: indexes.compactMap { (outlineView.item(atRow: $0) as? Node)?.row }, in: outlineView)
    }

    // MARK: NSOutlineViewDataSource

    public func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
        guard let node = item as? Node else { return topLevel.count }
        return isFlat ? 0 : node.sortedChildren.count
    }

    public func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
        guard let node = item as? Node else { return topLevel[index] }
        return node.sortedChildren[index]
    }

    public func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
        guard !isFlat, let node = item as? Node else { return false }
        return !node.children.isEmpty
    }

    public func outlineView(_ outlineView: NSOutlineView, sortDescriptorsDidChange oldDescriptors: [NSSortDescriptor]) {
        refresh()
        if outlineView.selectedRow >= 0 {
            outlineView.scrollRowToVisible(outlineView.selectedRow)
        }
    }

    public func outlineView(_ outlineView: NSOutlineView, pasteboardWriterForItem item: Any) -> (any NSPasteboardWriting)? {
        guard let node = item as? Node else { return nil }
        return columns.text(for: [node.row], in: outlineView) as NSString
    }

    // MARK: NSOutlineViewDelegate

    public func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
        guard let node = item as? Node else { return nil }
        return columns.makeView(for: node.row, in: tableColumn, of: outlineView, followLink: linkAction)
    }

    public func outlineView(_ outlineView: NSOutlineView, typeSelectStringFor tableColumn: NSTableColumn?, item: Any) -> String? {
        guard let node = item as? Node else { return nil }
        return columns.typeSelectString(for: node.row, in: tableColumn)
    }

    public func outlineViewItemDidExpand(_ notification: Notification) {
        guard !isUpdatingInCode, let node = notification.userInfo?["NSObject"] as? Node else { return }
        expandedIDs.insert(id(node.row))
    }

    public func outlineViewItemDidCollapse(_ notification: Notification) {
        guard !isUpdatingInCode, let node = notification.userInfo?["NSObject"] as? Node else { return }
        expandedIDs.remove(id(node.row))
    }

    public func outlineViewSelectionDidChange(_ notification: Notification) {
        guard !isUpdatingInCode else { return }
        onSelectionChange?(selectedRow)
    }
}
