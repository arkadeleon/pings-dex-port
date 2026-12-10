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
    /// A 16 px game icon followed by text, for name columns. Icon-only cells pass an empty
    /// `text` and supply `accessibilityLabel` for VoiceOver, tooltips and copying.
    case icon(String, text: String, accessibilityLabel: String? = nil)
    /// A sharpness gauge, or nothing for a weapon without one, drawn `maximumLength` units
    /// long.
    case sharpness(Sharpness?, maximumLength: Int = SharpnessView.defaultMaximumLength)

    /// The text the cell shows, also used for copying and type-select.
    var text: String {
        switch self {
        case .text(let text): text
        case .icon(_, let text, let accessibilityLabel): text.isEmpty ? (accessibilityLabel ?? "") : text
        case .sharpness(let sharpness, _): sharpness.map(SharpnessView.description(of:)) ?? ""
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
    /// A game icon the header shows instead of the title, as the exe's hitzone grid does. The
    /// title still names the column in its tooltip, the header's menu and VoiceOver.
    var headerIcon: String?
    /// Whether the header shows the title. A narrow column of icons, such as a horn melody's
    /// notes, leaves it blank as the exe does; the title still names it in its tooltip, the
    /// header's menu and VoiceOver.
    var showsTitle = true
    /// Whether the column starts hidden, until the user shows it; the autosaved layout wins.
    var isHiddenByDefault = false
    let cell: (Row) -> TableCell
    /// Clicking the header sorts by this order; `nil` makes the column unsortable.
    var areInIncreasingOrder: ((Row, Row) -> Bool)?
    /// A cell's colors and weight, such as a monster's shaded element hitzones.
    var style: ((Row) -> TableCellStyle?)?
}

/// How a cell stands out from the others: a fill behind it, its text color and weight.
nonisolated struct TableCellStyle: Hashable, Sendable {
    var background: RGBColor?
    /// The text color on `background`; the cell's usual color when `nil`.
    var textColor: RGBColor?
    var isBold = false
}

/// A fixed sRGB color, as the exe's `Color.FromArgb` gives them.
nonisolated struct RGBColor: Hashable, Sendable {
    let red: UInt8
    let green: UInt8
    let blue: UInt8

    init(_ red: UInt8, _ green: UInt8, _ blue: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    static let white = RGBColor(255, 255, 255)
    static let black = RGBColor(0, 0, 0)

    var nsColor: NSColor {
        NSColor(srgbRed: CGFloat(red) / 255, green: CGFloat(green) / 255, blue: CGFloat(blue) / 255, alpha: 1)
    }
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

extension TableColumnSpec {
    /// A right-aligned database ID, such as the exe's # column, without grouping separators.
    static func identifier(_ id: String, title: String = "#", width: CGFloat = 40, _ value: @escaping (Row) -> Int) -> TableColumnSpec {
        formattedNumber(id, title: title, width: width, value: { Double(value($0)) }, text: { String(value($0)) })
    }

    /// A right-aligned number column whose text is formatted, such as a percentage, and which
    /// sorts by value.
    static func formattedNumber(_ id: String, title: String, width: CGFloat = 70, value: @escaping (Row) -> Double, text: @escaping (Row) -> String) -> TableColumnSpec {
        TableColumnSpec(
            id: id,
            title: title,
            width: width,
            alignment: .right,
            isMonospacedDigits: true,
            cell: { .text(text($0)) },
            areInIncreasingOrder: { value($0) < value($1) }
        )
    }
}

/// Number formats shared by tables and detail panes.
nonisolated enum NumberText {
    /// `1,000`, with 0 shown as an en dash, as the exe's `#,##0;-#,##0;-` grids blank zeros.
    static func dashForZero(_ value: Int) -> String {
        value == 0 ? "–" : value.formatted()
    }

    /// A 0–1 fraction as a whole percentage with its sign, such as `15%` or `-30%`, and 0 as
    /// an en dash, as the exe's `0%;-0%;-` format shows affinity.
    static func percentOrDash(_ fraction: Double) -> String {
        let percent = Int((fraction * 100).rounded())
        return percent == 0 ? "–" : "\(percent)%"
    }

    /// A number with its sign, such as `+5` or `-5`, and 0 as an en dash, as the exe's
    /// `+0;-0;-` format shows defense.
    static func signedOrDash(_ value: Int) -> String {
        value == 0 ? "–" : value.formatted(.number.sign(strategy: .always()))
    }
}
