//
//  TableColumnSet.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// A table's columns, and what lists and outlines do with them alike: set up the header,
/// make cells, sort and copy rows.
@MainActor
public final class TableColumnSet<Row> {
    public let specs: [TableColumnSpec<Row>]
    /// The name column: the one that can't be hidden, or else the first. Type-select matches
    /// it, and in a fitted table it takes the spare width, wherever it sits, such as after a
    /// leading # column.
    public let nameColumn: TableColumnSpec<Row>?
    private var columnMenu: ColumnMenu?

    public init(_ specs: [TableColumnSpec<Row>]) {
        self.specs = specs
        nameColumn = specs.first { !$0.isHideable } ?? specs.first
    }

    public func spec(for column: NSTableColumn?) -> TableColumnSpec<Row>? {
        guard let column else { return nil }
        return specs.first { $0.id == column.identifier.rawValue }
    }

    /// Adds the columns to `tableView` with sortable, hideable headers, then restores the
    /// autosaved layout and sort.
    public func install(in tableView: NSTableView, autosaveName: String) {
        for spec in specs {
            let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(spec.id))
            column.title = spec.title
            column.headerCell.alignment = spec.alignment
            if let headerIcon = spec.headerIcon, let image = NSImage.pixelArt(named: headerIcon) {
                column.headerCell.attributedStringValue = Self.headerTitle(image, alignment: spec.alignment)
                column.headerCell.setAccessibilityLabel(spec.title)
                column.headerToolTip = spec.title
            } else if !spec.showsTitle {
                column.title = ""
                column.headerCell.setAccessibilityLabel(spec.title)
                column.headerToolTip = spec.title
            }
            column.width = spec.width
            column.minWidth = spec.minWidth
            column.isHidden = spec.isHiddenByDefault
            if spec.areInIncreasingOrder != nil {
                column.sortDescriptorPrototype = NSSortDescriptor(key: spec.id, ascending: true)
            }
            tableView.addTableColumn(column)
        }
        // Restoring the autosaved layout and sort needs the columns in place first.
        tableView.autosaveName = autosaveName
        tableView.autosaveTableColumns = true

        let fixed = Set(specs.filter { !$0.isHideable }.map { NSUserInterfaceItemIdentifier($0.id) })
        let titles = Dictionary(uniqueKeysWithValues: specs.map { (NSUserInterfaceItemIdentifier($0.id), $0.title) })
        columnMenu = ColumnMenu(tableView: tableView, fixedColumns: fixed, titles: titles)
    }

    /// A header showing `image` in place of text.
    private static func headerTitle(_ image: NSImage, alignment: NSTextAlignment) -> NSAttributedString {
        let attachment = NSTextAttachment()
        attachment.image = image
        attachment.bounds = NSRect(x: 0, y: -3, width: image.size.width, height: image.size.height)
        let title = NSMutableAttributedString(attachment: attachment)
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = alignment
        title.addAttribute(.paragraphStyle, value: paragraphStyle, range: NSRange(location: 0, length: title.length))
        return title
    }

    /// `row`'s cell in `column`, reusing one of `tableView`'s cells.
    public func makeView(for row: Row, in column: NSTableColumn?, of tableView: NSTableView, followLink: ((Row, String) -> (() -> Void)?)?) -> NSView? {
        guard let spec = spec(for: column) else { return nil }
        let cell: TableCellView
        switch spec.cell(row) {
        case .custom(_, let fillsRow, let makeView):
            let content = makeView(tableView)
            if fillsRow {
                return content
            }
            let containerID = NSUserInterfaceItemIdentifier("DexCustomCell-\(spec.id)")
            let container = tableView.makeView(withIdentifier: containerID, owner: nil) as? CustomCellContainerView
                ?? CustomCellContainerView(identifier: containerID)
            container.setContent(content, alignment: spec.alignment)
            return container
        case .text(let text):
            cell = tableView.makeView(withIdentifier: TableCellView.textIdentifier, owner: nil) as? TableCellView ?? TableCellView(hasIcon: false)
            cell.textField?.stringValue = text
            cell.iconAccessibilityLabel = nil
        case .icon(let name, let text, let accessibilityLabel):
            cell = tableView.makeView(withIdentifier: TableCellView.iconIdentifier, owner: nil) as? TableCellView ?? TableCellView(hasIcon: true)
            cell.icon = NSImage(named: name)
            cell.textField?.stringValue = text
            cell.iconAccessibilityLabel = accessibilityLabel
        }
        cell.textField?.alignment = spec.alignment
        cell.isMonospacedDigits = spec.isMonospacedDigits
        cell.style = spec.style?(row)
        cell.followLink = followLink?(row, spec.id)
        return cell
    }

    /// The name column's text, for type-select, whatever column was clicked.
    public func typeSelectString(for row: Row, in column: NSTableColumn?) -> String? {
        guard let nameColumn, column?.identifier.rawValue == nameColumn.id else { return nil }
        return nameColumn.cell(row).text
    }

    /// The visible columns' text for `rows`, tab-separated, one line per row.
    public func text(for rows: [Row], in tableView: NSTableView) -> String {
        let visible = tableView.tableColumns.filter { !$0.isHidden }.compactMap(spec(for:))
        return rows.map { row in
            visible.map { $0.cell(row).text }.joined(separator: "\t")
        }.joined(separator: "\n")
    }

    /// `items` sorted by the table's sort, keeping source order for ties so equal values stay
    /// in game order; unchanged without a sort.
    public func sorted<Item>(_ items: [Item], by sortDescriptors: [NSSortDescriptor], row: (Item) -> Row) -> [Item] {
        guard let descriptor = sortDescriptors.first,
              let spec = specs.first(where: { $0.id == descriptor.key }),
              let areInIncreasingOrder = spec.areInIncreasingOrder else { return items }
        return items.enumerated().sorted { a, b in
            if areInIncreasingOrder(row(a.element), row(b.element)) { return descriptor.ascending }
            if areInIncreasingOrder(row(b.element), row(a.element)) { return !descriptor.ascending }
            return a.offset < b.offset
        }.map(\.element)
    }
}

/// Centers a custom cell view vertically at its intrinsic height so `NSTableView` doesn't stretch
/// badges or compact controls to the full row height.
private final class CustomCellContainerView: NSTableCellView {
    private weak var hostedView: NSView?
    private var hostedAlignment: NSTextAlignment?
    private var hostedConstraints: [NSLayoutConstraint] = []

    init(identifier: NSUserInterfaceItemIdentifier) {
        super.init(frame: .zero)
        self.identifier = identifier
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setContent(_ content: NSView, alignment: NSTextAlignment) {
        if hostedView === content, hostedAlignment == alignment {
            return
        }
        NSLayoutConstraint.deactivate(hostedConstraints)
        hostedConstraints.removeAll()
        if hostedView !== content {
            hostedView?.removeFromSuperview()
            content.translatesAutoresizingMaskIntoConstraints = false
            addSubview(content)
            hostedView = content
        }
        var constraints = [
            content.centerYAnchor.constraint(equalTo: centerYAnchor),
            content.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: 1),
            content.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -1),
        ]
        switch alignment {
        case .right:
            constraints += [
                content.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
                content.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 2),
            ]
        case .center:
            constraints += [
                content.centerXAnchor.constraint(equalTo: centerXAnchor),
                content.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 2),
                content.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -2),
            ]
        default:
            constraints += [
                content.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
                content.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -2),
            ]
        }
        NSLayoutConstraint.activate(constraints)
        hostedConstraints = constraints
        hostedAlignment = alignment
    }
}
