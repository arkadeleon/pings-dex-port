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
    /// A 16 px game icon followed by text.
    case icon(String, String)
    /// A count, right-aligned.
    case number(Int)
    /// A 0–1 fraction shown as a percentage, right-aligned.
    case percent(Double)

    var text: String {
        switch self {
        case .text(let text), .icon(_, let text): text
        case .number(let value): value.formatted()
        case .percent(let fraction): fraction.formatted(.percent.precision(.fractionLength(0...1)))
        }
    }

    /// Numbers sort by value, and text the way Finder sorts names.
    static func areInIncreasingOrder(_ a: DetailValue, _ b: DetailValue) -> Bool {
        switch (a, b) {
        case (.number(let a), .number(let b)): a < b
        case (.percent(let a), .percent(let b)): a < b
        default: a.text.localizedStandardCompare(b.text) == .orderedAscending
        }
    }
}

/// A row of a detail table: one value per column, and where the row leads, if anywhere.
nonisolated struct DetailRow: Hashable, Sendable {
    /// The row's position in the query's order, which keeps the selection through a sort.
    let index: Int
    let values: [DetailValue]
    var link: Destination?
}

/// One column of a detail table.
nonisolated struct DetailColumn: Sendable {
    let id: String
    let title: String
    var width: CGFloat = 70
    var alignment: NSTextAlignment = .left

    /// The first column, usually an icon and name; it takes the table's spare width.
    static func name(_ id: String, title: String, width: CGFloat = 200) -> DetailColumn {
        DetailColumn(id: id, title: title, width: width)
    }

    static func text(_ id: String, title: String, width: CGFloat = 110) -> DetailColumn {
        DetailColumn(id: id, title: title, width: width)
    }

    /// Numbers, percentages and short quantities such as `2 ~ 4`.
    static func number(_ id: String, title: String, width: CGFloat = 44) -> DetailColumn {
        DetailColumn(id: id, title: title, width: width, alignment: .right)
    }
}

/// A non-scrolling table in a detail pane, sized to its rows. It sorts, copies and drags like
/// a list. Rows with a link open on a double-click or Return (⌘ for a new tab), and offer
/// Open in New Tab and Open in New Window in their context menu.
final class DetailTable {
    private let table: ListTable<DetailRow>
    private let navigator: Navigator

    var view: NSView { table.scrollView }
    var isEmpty: Bool { table.sourceRows.isEmpty }

    /// - Parameters:
    ///   - title: The section's title, which also names the table for VoiceOver.
    ///   - autosaveName: Names the autosaved column layout and sort; unique per table.
    init(title: String, autosaveName: String, columns: [DetailColumn], navigator: Navigator) {
        self.navigator = navigator
        table = ListTable(
            autosaveName: autosaveName,
            columns: columns.enumerated().map { index, column in
                TableColumnSpec(
                    id: column.id,
                    title: column.title,
                    width: column.width,
                    alignment: column.alignment,
                    isHideable: index > 0,
                    isMonospacedDigits: column.alignment == .right,
                    cell: { row in
                        switch row.values[index] {
                        case .icon(let name, let text): .icon(name, text: text)
                        case let value: .text(value.text)
                        }
                    },
                    areInIncreasingOrder: { DetailValue.areInIncreasingOrder($0.values[index], $1.values[index]) }
                )
            },
            id: \.index,
            fitsRows: true
        )

        let tableView = table.tableView
        tableView.setAccessibilityLabel(title)
        tableView.onOpen = { [unowned self, unowned tableView] row in
            guard let link = table.rows[row].link else { return }
            open(link, from: tableView, navigator: self.navigator)
        }
        tableView.menuForRow = { [unowned self, unowned tableView] row in
            makeRowMenu(opening: table.rows[row].link, copyingFrom: tableView)
        }
    }

    func setRows(_ rows: [DetailRow]) {
        table.setRows(rows)
    }
}
