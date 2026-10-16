//
//  TableColumnSpec.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// What one table cell shows.
enum TableCell {
    case text(String)
    /// A 16 px game icon followed by text, for name columns.
    case icon(String, text: String)

    /// The text the cell shows, also used for copying and type-select.
    var text: String {
        switch self {
        case .text(let text), .icon(_, let text): text
        }
    }
}

/// One column of a `ListTable`: its header, size, cell content and sort order.
struct TableColumnSpec<Row> {
    let id: String
    let title: String
    var width: CGFloat = 80
    var minWidth: CGFloat = 36
    var alignment: NSTextAlignment = .left
    /// Name columns can't be hidden from the header's menu.
    var isHideable = true
    var isMonospacedDigits = false
    let cell: (Row) -> TableCell
    /// Clicking the header sorts by this order; `nil` makes the column unsortable.
    var areInIncreasingOrder: ((Row, Row) -> Bool)?
}

extension TableColumnSpec {
    /// A text column sorted the way Finder sorts names.
    static func text(
        _ id: String,
        title: String,
        width: CGFloat = 200,
        isHideable: Bool = true,
        icon: ((Row) -> String)? = nil,
        _ text: @escaping (Row) -> String
    ) -> TableColumnSpec {
        TableColumnSpec(
            id: id,
            title: title,
            width: width,
            minWidth: 80,
            isHideable: isHideable,
            cell: { row in icon.map { .icon($0(row), text: text(row)) } ?? .text(text(row)) },
            areInIncreasingOrder: { text($0).localizedStandardCompare(text($1)) == .orderedAscending }
        )
    }

    /// A right-aligned number column with grouping separators, showing 0 as "–".
    static func number(_ id: String, title: String, width: CGFloat = 70, _ value: @escaping (Row) -> Int) -> TableColumnSpec {
        TableColumnSpec(
            id: id,
            title: title,
            width: width,
            alignment: .right,
            isMonospacedDigits: true,
            cell: { .text(NumberText.dashForZero(value($0))) },
            areInIncreasingOrder: { value($0) < value($1) }
        )
    }
}

/// Number formats shared by tables and detail panes.
enum NumberText {
    /// `1,000`, with 0 shown as an en dash, as the exe's `#,##0;-#,##0;-` grids blank zeros.
    static func dashForZero(_ value: Int) -> String {
        value == 0 ? "–" : value.formatted()
    }
}
