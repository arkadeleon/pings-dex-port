//
//  TableColumnSpec.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// What one table cell shows.
public enum TableCell {
    case text(String)
    /// A 16 px game icon followed by text, for name columns. Icon-only cells pass an empty
    /// `text` and supply `accessibilityLabel` for VoiceOver, tooltips and copying.
    case icon(String, text: String, accessibilityLabel: String? = nil)
    /// A custom table cell view rendered by a caller-provided factory, with plain text for copying and type-select.
    /// By default (`fillsRow: false`), the view is vertically centered at its intrinsic height and aligned
    /// horizontally to the column's alignment. Pass `fillsRow: true` for custom views that manage full-row layout.
    case custom(text: String, fillsRow: Bool = false, makeView: @MainActor (NSTableView) -> NSView)

    /// The text the cell shows, also used for copying and type-select.
    public var text: String {
        switch self {
        case .text(let text): text
        case .icon(_, let text, let accessibilityLabel): text.isEmpty ? (accessibilityLabel ?? "") : text
        case .custom(let text, _, _): text
        }
    }
}

/// One column of a `ListTable`: its header, size, cell content and sort order.
public struct TableColumnSpec<Row> {
    public let id: String
    public let title: String
    public var width: CGFloat
    public var minWidth: CGFloat
    public var alignment: NSTextAlignment
    /// Name columns can't be hidden from the header's menu.
    public var isHideable: Bool
    public var isMonospacedDigits: Bool
    /// A game icon the header shows instead of the title. The title still names the column in
    /// its tooltip, the header's menu and VoiceOver.
    public var headerIcon: String?
    /// Whether the header shows the title. A narrow column of icons leaves it blank; the title
    /// still names it in its tooltip, the header's menu and VoiceOver.
    public var showsTitle: Bool
    /// Whether the column starts hidden, until the user shows it; the autosaved layout wins.
    public var isHiddenByDefault: Bool
    public let cell: (Row) -> TableCell
    /// Clicking the header sorts by this order; `nil` makes the column unsortable.
    public var areInIncreasingOrder: ((Row, Row) -> Bool)?
    /// A cell's colors and weight, such as shaded element hitzones or type multipliers.
    public var style: ((Row) -> TableCellStyle?)?

    public init(
        id: String,
        title: String,
        width: CGFloat = 80,
        minWidth: CGFloat = 36,
        alignment: NSTextAlignment = .left,
        isHideable: Bool = true,
        isMonospacedDigits: Bool = false,
        headerIcon: String? = nil,
        showsTitle: Bool = true,
        isHiddenByDefault: Bool = false,
        cell: @escaping (Row) -> TableCell,
        areInIncreasingOrder: ((Row, Row) -> Bool)? = nil,
        style: ((Row) -> TableCellStyle?)? = nil
    ) {
        self.id = id
        self.title = title
        self.width = width
        self.minWidth = minWidth
        self.alignment = alignment
        self.isHideable = isHideable
        self.isMonospacedDigits = isMonospacedDigits
        self.headerIcon = headerIcon
        self.showsTitle = showsTitle
        self.isHiddenByDefault = isHiddenByDefault
        self.cell = cell
        self.areInIncreasingOrder = areInIncreasingOrder
        self.style = style
    }
}

/// How a cell stands out from the others: a fill behind it, its text color and weight.
public struct TableCellStyle: Hashable, Sendable {
    public var background: DexColor?
    /// The text color on `background`; the cell's usual color when `nil`.
    public var textColor: DexColor?
    public var isBold: Bool

    public init(background: DexColor? = nil, textColor: DexColor? = nil, isBold: Bool = false) {
        self.background = background
        self.textColor = textColor
        self.isBold = isBold
    }
}

/// A fixed sRGB color, as the original Windows apps' `Color.FromArgb` values give them.
public struct DexColor: Hashable, Sendable {
    public let red: UInt8
    public let green: UInt8
    public let blue: UInt8

    public init(_ red: UInt8, _ green: UInt8, _ blue: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    public static let white = DexColor(255, 255, 255)
    public static let black = DexColor(0, 0, 0)

    public var nsColor: NSColor {
        NSColor(srgbRed: CGFloat(red) / 255, green: CGFloat(green) / 255, blue: CGFloat(blue) / 255, alpha: 1)
    }
}

public extension TableColumnSpec {
    /// A text column sorted the way Finder sorts names.
    static func text(
        _ id: String,
        title: String,
        width: CGFloat = 200,
        minWidth: CGFloat = 80,
        isHideable: Bool = true,
        icon: ((Row) -> String)? = nil,
        _ text: @escaping (Row) -> String
    ) -> TableColumnSpec {
        TableColumnSpec(
            id: id,
            title: title,
            width: width,
            minWidth: minWidth,
            isHideable: isHideable,
            cell: { row in icon.map { .icon($0(row), text: text(row)) } ?? .text(text(row)) },
            areInIncreasingOrder: { text($0).localizedStandardCompare(text($1)) == .orderedAscending }
        )
    }

    /// A right-aligned number column with grouping separators, showing 0 as "–".
    static func number(_ id: String, title: String, width: CGFloat = 70, minWidth: CGFloat = 36, _ value: @escaping (Row) -> Int) -> TableColumnSpec {
        TableColumnSpec(
            id: id,
            title: title,
            width: width,
            minWidth: minWidth,
            alignment: .right,
            isMonospacedDigits: true,
            cell: { .text(NumberText.dashForZero(value($0))) },
            areInIncreasingOrder: { value($0) < value($1) }
        )
    }

    /// A right-aligned database ID, such as the `#` column, without grouping separators.
    static func identifier(_ id: String, title: String = "#", width: CGFloat = 40, minWidth: CGFloat = 36, _ value: @escaping (Row) -> Int) -> TableColumnSpec {
        formattedNumber(id, title: title, width: width, minWidth: minWidth, value: { Double(value($0)) }, text: { String(value($0)) })
    }

    /// A right-aligned number column whose text is formatted, such as a percentage, and which
    /// sorts by value.
    static func formattedNumber(_ id: String, title: String, width: CGFloat = 70, minWidth: CGFloat = 36, value: @escaping (Row) -> Double, text: @escaping (Row) -> String) -> TableColumnSpec {
        TableColumnSpec(
            id: id,
            title: title,
            width: width,
            minWidth: minWidth,
            alignment: .right,
            isMonospacedDigits: true,
            cell: { .text(text($0)) },
            areInIncreasingOrder: { value($0) < value($1) }
        )
    }
}

/// Number formats shared by tables and detail panes.
public enum NumberText {
    /// `1,000`, with 0 shown as an en dash.
    public static func dashForZero(_ value: Int) -> String {
        value == 0 ? "–" : value.formatted()
    }

    /// A 0–1 fraction as a whole percentage with its sign, such as `15%` or `-30%`, and 0 as
    /// an en dash.
    public static func percentOrDash(_ fraction: Double) -> String {
        let percent = Int((fraction * 100).rounded())
        return percent == 0 ? "–" : "\(percent)%"
    }

    /// A number with its sign, such as `+5` or `-5`, and 0 as an en dash.
    public static func signedOrDash(_ value: Int) -> String {
        value == 0 ? "–" : value.formatted(.number.sign(strategy: .always()))
    }
}
