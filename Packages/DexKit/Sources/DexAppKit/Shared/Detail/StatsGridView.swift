//
//  StatsGridView.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// Label–value pairs laid out like a Get Info panel: right-aligned labels, then values.
public final class StatsGridView: NSView {
    private let gridView = NSGridView()

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        gridView.rowSpacing = 4
        gridView.columnSpacing = 8
        gridView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(gridView)
        NSLayoutConstraint.activate([
            gridView.topAnchor.constraint(equalTo: topAnchor),
            gridView.bottomAnchor.constraint(equalTo: bottomAnchor),
            gridView.leadingAnchor.constraint(equalTo: leadingAnchor),
            gridView.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// Replaces the rows with text values.
    public func setRows(_ rows: [(label: String, value: String)]) {
        setRows(views: rows.map { ($0.label, Self.valueField($0.value)) })
    }

    /// A selectable text value with monospaced digits.
    public static func valueField(_ text: String) -> NSTextField {
        let value = NSTextField(labelWithString: text)
        value.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        value.isSelectable = true
        return value
    }

    /// Replaces the rows with any values, such as a row of icons or a custom gauge.
    public func setRows(views rows: [(label: String, value: NSView)]) {
        // Removing a row leaves its views in the grid, so they're removed first.
        while gridView.numberOfRows > 0 {
            let row = gridView.row(at: 0)
            for index in 0..<row.numberOfCells {
                row.cell(at: index).contentView?.removeFromSuperview()
            }
            gridView.removeRow(at: 0)
        }
        for row in rows {
            let label = NSTextField(labelWithString: row.label + ":")
            label.textColor = .secondaryLabelColor
            gridView.addRow(with: [label, row.value])
        }
        if gridView.numberOfColumns > 0 {
            gridView.column(at: 0).xPlacement = .trailing
        }
    }
}
