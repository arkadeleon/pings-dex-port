//
//  ResistanceRow.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/18.
//

import AppKit

extension ResistanceShade {
    /// The five resistances as forms `q` and `u` show them: each element's icon, then the value
    /// on the exe's color ramp.
    static func row(_ resistances: [Int], style: (Int) -> TableCellStyle? = style(for:)) -> NSView {
        let items = zip(iconNames, resistances).enumerated().map { index, element -> NSView in
            let icon = PixelImageView()
            icon.image = NSImage(named: element.0)
            let value = ShadedValueView(text: NumberText.signedOrDash(element.1), style: style(element.1))
            let item = NSStackView(views: [icon, value])
            item.spacing = 3
            item.setAccessibilityElement(true)
            item.setAccessibilityRole(.staticText)
            item.setAccessibilityLabel("\(titles[index]) \(NumberText.signedOrDash(element.1))")
            NSLayoutConstraint.activate([
                icon.widthAnchor.constraint(equalToConstant: 16),
                icon.heightAnchor.constraint(equalToConstant: 16),
            ])
            return item
        }
        let row = NSStackView(views: items)
        row.spacing = 10
        return row
    }
}

/// A number on a rounded fill, as a shaded table cell draws it.
final class ShadedValueView: NSView {
    private let field: NSTextField
    private let style: TableCellStyle?

    init(text: String, style: TableCellStyle?) {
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

    override func draw(_ dirtyRect: NSRect) {
        guard let background = style?.background else { return }
        background.nsColor.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 4, yRadius: 4).fill()
    }
}
