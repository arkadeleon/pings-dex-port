//
//  StatsGridView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// Label–value pairs laid out like a Get Info panel: right-aligned labels, then values.
final class StatsGridView: NSView {
    private let gridView = NSGridView()

    override init(frame frameRect: NSRect) {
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

    /// Replaces the rows.
    func setRows(_ rows: [(label: String, value: String)]) {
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
            let value = NSTextField(labelWithString: row.value)
            value.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
            value.isSelectable = true
            gridView.addRow(with: [label, value])
        }
        if gridView.numberOfColumns > 0 {
            gridView.column(at: 0).xPlacement = .trailing
        }
    }
}
