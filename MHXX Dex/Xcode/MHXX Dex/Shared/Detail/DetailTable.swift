//
//  DetailTable.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// One cell value of a detail table row.
nonisolated enum DetailValue: Hashable, Sendable {
    case text(String)
    /// A 16 px game icon followed by text, with an optional VoiceOver label when `text` is empty.
    case icon(String, String, accessibilityLabel: String? = nil)
    /// A count, right-aligned.
    case number(Int)
    /// A 0–1 fraction shown as a percentage, right-aligned.
    case percent(Double)
    /// A number, right-aligned, with 0 and below shown as "–" like the exe's `0;-;-` and
    /// `#,##0;--;--` formats, which blank a hitzone of 0 or a duration of −1.
    case dashedNumber(Int)
    /// A number with its sign, such as `+3` or `-2`, and 0 as "–", like the exe's `+0;-0;-`.
    case signedNumber(Int)

    var text: String {
        switch self {
        case .text(let text): text
        case .icon(_, let text, let accessibilityLabel): text.isEmpty ? (accessibilityLabel ?? "") : text
        case .number(let value): value.formatted()
        case .percent(let fraction): fraction.formatted(.percent.precision(.fractionLength(0...1)))
        case .dashedNumber(let value): value > 0 ? value.formatted() : "–"
        case .signedNumber(let value): NumberText.signedOrDash(value)
        }
    }

    /// Numbers sort by value, and text the way Finder sorts names.
    static func areInIncreasingOrder(_ a: DetailValue, _ b: DetailValue) -> Bool {
        switch (a, b) {
        case (.number(let a), .number(let b)), (.dashedNumber(let a), .dashedNumber(let b)), (.signedNumber(let a), .signedNumber(let b)): a < b
        case (.percent(let a), .percent(let b)): a < b
        default: a.text.localizedStandardCompare(b.text) == .orderedAscending
        }
    }
}

/// A row of a detail table: one value per column, and where its cells lead.
nonisolated struct DetailRow: Hashable, Sendable {
    /// The row's position in the query's order, which keeps the selection through a sort.
    let index: Int
    let values: [DetailValue]
    /// Where each linked cell leads, by column index. A combination row links both items.
    var links: [Int: Destination] = [:]
    /// How cells stand out, by column index, such as a hitzone's element shading.
    var styles: [Int: TableCellStyle] = [:]

    /// The row's main link, its first linked cell's, for Return and the context menu.
    var link: Destination? {
        links.keys.min().flatMap { links[$0] }
    }
}

/// One column of a detail table.
nonisolated struct DetailColumn: Sendable {
    let id: String
    let title: String
    var width: CGFloat = 70
    var alignment: NSTextAlignment = .left
    /// The name column can't be hidden and takes the table's spare width.
    var isName = false
    /// A game icon the header shows in place of the title.
    var headerIcon: String?
    /// Whether the header shows the title; see `TableColumnSpec.showsTitle`.
    var showsTitle = true

    /// The name column, usually an icon and name; it takes the table's spare width.
    static func name(_ id: String, title: String, width: CGFloat = 200) -> DetailColumn {
        DetailColumn(id: id, title: title, width: width, isName: true)
    }

    static func text(_ id: String, title: String, width: CGFloat = 110) -> DetailColumn {
        DetailColumn(id: id, title: title, width: width)
    }

    /// Numbers, percentages and short quantities such as `2 ~ 4`.
    static func number(_ id: String, title: String, width: CGFloat = 44, headerIcon: String? = nil) -> DetailColumn {
        DetailColumn(id: id, title: title, width: width, alignment: .right, headerIcon: headerIcon)
    }
}

/// A non-scrolling table in a detail pane, sized to its rows. It sorts, copies and drags like
/// a list.
///
/// Linked cells show an arrow while the pointer is over them. A double-click opens the clicked
/// cell's link, or else the row's main link; Return opens the main link. ⌘ opens it in a new
/// tab. The context menu offers Open in New Tab and Open in New Window.
final class DetailTable {
    private let table: ListTable<DetailRow>
    private let navigator: Navigator
    private let columnIDs: [String]
    private weak var selectionGroup: DetailSelectionGroup?

    var view: NSView { table.scrollView }
    var isEmpty: Bool { table.sourceRows.isEmpty }

    /// - Parameters:
    ///   - title: The section's title, which also names the table for VoiceOver.
    ///   - autosaveName: Names the autosaved column layout and sort; unique per table.
    ///   - selectionGroup: The pane's tables, of which only one keeps a selection.
    ///   - columnSpacing: The space between columns, narrower than usual for a table of many
    ///     small numbers such as a hitzone grid.
    init(title: String, autosaveName: String, columns: [DetailColumn], navigator: Navigator, selectionGroup: DetailSelectionGroup? = nil, columnSpacing: CGFloat? = nil) {
        self.navigator = navigator
        self.selectionGroup = selectionGroup
        columnIDs = columns.map(\.id)
        table = ListTable(
            autosaveName: autosaveName,
            columns: columns.enumerated().map { index, column in
                TableColumnSpec(
                    id: column.id,
                    title: column.title,
                    width: column.width,
                    minWidth: min(36, column.width),
                    alignment: column.alignment,
                    isHideable: !column.isName,
                    isMonospacedDigits: column.alignment == .right,
                    headerIcon: column.headerIcon,
                    showsTitle: column.showsTitle,
                    cell: { row in
                        switch row.values[index] {
                        case .icon(let name, let text, let accessibilityLabel): .icon(name, text: text, accessibilityLabel: accessibilityLabel)
                        case let value: .text(value.text)
                        }
                    },
                    areInIncreasingOrder: { DetailValue.areInIncreasingOrder($0.values[index], $1.values[index]) },
                    style: { $0.styles[index] }
                )
            },
            id: \.index,
            fitsRows: true
        )

        let tableView = table.tableView
        tableView.setAccessibilityLabel(title)
        if let columnSpacing {
            tableView.intercellSpacing.width = columnSpacing
        }
        table.linkAction = { [unowned self, unowned tableView] row, columnID in
            guard let index = columnIDs.firstIndex(of: columnID), let link = row.links[index] else { return nil }
            return { [navigator] in open(link, from: tableView, navigator: navigator) }
        }
        tableView.onOpen = { [unowned self, unowned tableView] row in
            guard let link = link(at: row) else { return }
            open(link, from: tableView, navigator: navigator)
        }
        tableView.menuForRow = { [unowned self, unowned tableView] row in
            makeRowMenu(opening: link(at: row), copyingFrom: tableView)
        }
        table.onSelectionChange = { [unowned self] _ in
            if table.tableView.numberOfSelectedRows > 0 {
                selectionGroup?.tableDidSelect(self)
            }
        }
        selectionGroup?.add(self)
    }

    /// The clicked cell's link when it has one, otherwise the row's main link.
    private func link(at row: Int) -> Destination? {
        let tableView = table.tableView
        let detailRow = table.rows[row]
        if tableView.clickedRow == row, tableView.tableColumns.indices.contains(tableView.clickedColumn),
           let index = columnIDs.firstIndex(of: tableView.tableColumns[tableView.clickedColumn].identifier.rawValue),
           let link = detailRow.links[index] {
            return link
        }
        return detailRow.link
    }

    /// Replaces the rows. The selection is kept only for the same entry, such as after a
    /// language change.
    func setRows(_ rows: [DetailRow], keepsSelection: Bool = false) {
        if !keepsSelection {
            table.clearSelection()
        }
        table.setRows(rows)
    }

    fileprivate func clearSelection() {
        table.clearSelection()
    }
}

/// The tables of one detail pane, of which only the last one clicked keeps its selection, so
/// the pane shows one selected row and Copy copies what's seen.
final class DetailSelectionGroup {
    private var tables: [WeakTable] = []

    fileprivate func add(_ table: DetailTable) {
        tables.append(WeakTable(table: table))
    }

    fileprivate func tableDidSelect(_ selected: DetailTable) {
        for case let table? in tables.map(\.table) where table !== selected {
            table.clearSelection()
        }
    }

    private struct WeakTable {
        weak var table: DetailTable?
    }
}
