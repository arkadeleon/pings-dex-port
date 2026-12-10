//
//  ShadedValueView.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/18.
//

import AppKit

/// A value on a rounded fill, as a shaded table cell draws it.
public final class ShadedValueView: NSView {
    private let field: NSTextField
    private let style: TableCellStyle?

    public init(text: String, style: TableCellStyle?) {
        field = NSTextField(labelWithString: text)
        self.style = style
        super.init(frame: .zero)
        field.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        field.textColor = style?.textColor?.nsColor ?? .labelColor
        field.alignment = .center
        field.translatesAutoresizingMaskIntoConstraints = false
        addSubview(field)
        NSLayoutConstraint.activate([
            field.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            field.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            field.topAnchor.constraint(equalTo: topAnchor, constant: 1),
            field.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -1),
            widthAnchor.constraint(greaterThanOrEqualToConstant: 30),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func draw(_ dirtyRect: NSRect) {
        guard let background = style?.background else { return }
        background.nsColor.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 4, yRadius: 4).fill()
    }
}
