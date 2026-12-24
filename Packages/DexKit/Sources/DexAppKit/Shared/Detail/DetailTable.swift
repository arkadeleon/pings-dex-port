//
//  DetailTable.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// A colored pill badge rendered inside a `DetailTable` cell.
public struct DetailBadge: Hashable, Sendable {
    public let text: String
    public let background: DexColor
    public let textColor: DexColor

    public init(text: String, background: DexColor, textColor: DexColor = .white) {
        self.text = text
        self.background = background
        self.textColor = textColor
    }
}

/// One cell value of a detail table row.
public enum DetailValue: Hashable, Sendable {
    case text(String)
    /// A 16 px game icon followed by text, with an optional VoiceOver label when `text` is empty.
    case icon(String, String, accessibilityLabel: String? = nil)
    /// One or more colored pill badges laid out horizontally.
    case badges([DetailBadge])
    /// A count, right-aligned.
    case number(Int)
    /// A 0–1 fraction shown as a percentage, right-aligned.
    case percent(Double)
    /// A number, right-aligned, with 0 and below shown as "–".
    case dashedNumber(Int)
    /// A number with its sign, such as `+3` or `-2`, and 0 as "–".
    case signedNumber(Int)

    public var text: String {
        switch self {
        case .text(let text): text
        case .icon(_, let text, let accessibilityLabel): text.isEmpty ? (accessibilityLabel ?? "") : text
        case .badges(let badges): badges.map(\.text).joined(separator: " / ")
        case .number(let value): value.formatted()
        case .percent(let fraction): fraction.formatted(.percent.precision(.fractionLength(0...1)))
        case .dashedNumber(let value): value > 0 ? value.formatted() : "–"
        case .signedNumber(let value): NumberText.signedOrDash(value)
        }
    }

    /// Numbers sort by value, and text the way Finder sorts names.
    public static func areInIncreasingOrder(_ a: DetailValue, _ b: DetailValue) -> Bool {
        switch (a, b) {
        case (.number(let a), .number(let b)), (.dashedNumber(let a), .dashedNumber(let b)), (.signedNumber(let a), .signedNumber(let b)): a < b
        case (.percent(let a), .percent(let b)): a < b
        default: a.text.localizedStandardCompare(b.text) == .orderedAscending
        }
    }
}

/// A row of a detail table: one value per column, and where its cells lead.
public struct DetailRow: Hashable, Sendable {
    /// The row's position in the query's order, which keeps the selection through a sort.
    public let index: Int
    public let values: [DetailValue]
    /// Where each linked cell leads, by column index.
    public var links: [Int : DexDestination]
    /// How cells stand out, by column index, such as shaded hitzones or type effectiveness.
    public var styles: [Int : TableCellStyle]

    public init(
        index: Int,
        values: [DetailValue],
        links: [Int : DexDestination] = [:],
        styles: [Int : TableCellStyle] = [:]
    ) {
        self.index = index
        self.values = values
        self.links = links
        self.styles = styles
    }

    /// The row's main link, its first linked cell's, for Return and the context menu.
    public var link: DexDestination? {
        links.keys.min().flatMap { links[$0] }
    }
}

/// One column of a detail table.
public struct DetailColumn: Sendable {
    public let id: String
    public let title: String
    public var width: CGFloat
    public var alignment: NSTextAlignment
    /// The name column can't be hidden and takes the table's spare width.
    public var isName: Bool
    /// A game icon the header shows in place of the title.
    public var headerIcon: String?
    /// Whether the header shows the title; see `TableColumnSpec.showsTitle`.
    public var showsTitle: Bool

    public init(
        id: String,
        title: String,
        width: CGFloat = 70,
        alignment: NSTextAlignment = .left,
        isName: Bool = false,
        headerIcon: String? = nil,
        showsTitle: Bool = true
    ) {
        self.id = id
        self.title = title
        self.width = width
        self.alignment = alignment
        self.isName = isName
        self.headerIcon = headerIcon
        self.showsTitle = showsTitle
    }

    /// The name column, usually an icon and name; it takes the table's spare width.
    public static func name(_ id: String, title: String, width: CGFloat = 200) -> DetailColumn {
        DetailColumn(id: id, title: title, width: width, isName: true)
    }

    public static func text(_ id: String, title: String, width: CGFloat = 110) -> DetailColumn {
        DetailColumn(id: id, title: title, width: width)
    }

    /// Numbers, percentages and short quantities such as `2 ~ 4`.
    public static func number(_ id: String, title: String, width: CGFloat = 44, headerIcon: String? = nil) -> DetailColumn {
        DetailColumn(id: id, title: title, width: width, alignment: .right, headerIcon: headerIcon)
    }
}

/// A non-scrolling table in a detail pane, sized to its rows. It sorts, copies and drags like
/// a list.
///
/// Linked cells show an arrow while the pointer is over them. A double-click opens the clicked
/// cell's link, or else the row's main link; Return opens the main link. ⌘ opens it in a new
/// tab. The context menu offers Open in New Tab and Open in New Window.
@MainActor
public final class DetailTable {
    private let table: ListTable<DetailRow>
    private let navigator: DexNavigator
    private let columnIDs: [String]
    private weak var selectionGroup: DetailSelectionGroup?

    public var view: NSView { table.scrollView }
    public var isEmpty: Bool { table.sourceRows.isEmpty }

    /// - Parameters:
    ///   - title: The section's title, which also names the table for VoiceOver.
    ///   - autosaveName: Names the autosaved column layout and sort; unique per table.
    ///   - selectionGroup: The pane's tables, of which only one keeps a selection.
    ///   - columnSpacing: The space between columns, narrower than usual for a table of many
    ///     small numbers such as a hitzone grid.
    public init(
        title: String,
        autosaveName: String,
        columns: [DetailColumn],
        navigator: DexNavigator,
        selectionGroup: DetailSelectionGroup? = nil,
        columnSpacing: CGFloat? = nil
    ) {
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
                        case .badges(let badges): .custom(text: badges.map(\.text).joined(separator: " / ")) { _ in DetailBadgeListView(badges: badges) }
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
        table.bindLinks(to: navigator) { [columnIDs] row, columnID in
            guard let index = columnIDs.firstIndex(of: columnID) else { return nil }
            return row.links[index]
        }
        table.onSelectionChange = { [unowned self] _ in
            if table.tableView.numberOfSelectedRows > 0 {
                selectionGroup?.tableDidSelect(self)
            }
        }
        selectionGroup?.add(self)
    }

    /// Replaces the rows. The selection is kept only for the same entry, such as after a
    /// language change.
    public func setRows(_ rows: [DetailRow], keepsSelection: Bool = false) {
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
@MainActor
public final class DetailSelectionGroup {
    private var tables: [WeakTable] = []

    public init() {}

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

/// Renders one or more `DetailBadge` pills horizontally inside a `DetailTable` cell.
@MainActor
private final class DetailBadgeListView: NSStackView {
    init(badges: [DetailBadge]) {
        super.init(frame: .zero)
        orientation = .horizontal
        alignment = .centerY
        spacing = 4

        for badge in badges {
            let label = NSTextField(labelWithString: badge.text)
            label.font = .systemFont(ofSize: NSFont.smallSystemFontSize - 1, weight: .semibold)
            label.textColor = badge.textColor.nsColor
            label.alignment = .center
            label.lineBreakMode = .byTruncatingTail
            label.translatesAutoresizingMaskIntoConstraints = false

            let pill = NSView()
            pill.wantsLayer = true
            pill.layer?.backgroundColor = badge.background.nsColor.cgColor
            pill.layer?.cornerRadius = 4
            pill.translatesAutoresizingMaskIntoConstraints = false
            pill.addSubview(label)

            NSLayoutConstraint.activate([
                label.leadingAnchor.constraint(equalTo: pill.leadingAnchor, constant: 6),
                label.trailingAnchor.constraint(equalTo: pill.trailingAnchor, constant: -6),
                label.topAnchor.constraint(equalTo: pill.topAnchor, constant: 1),
                label.bottomAnchor.constraint(equalTo: pill.bottomAnchor, constant: -1),
            ])
            addArrangedSubview(pill)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
