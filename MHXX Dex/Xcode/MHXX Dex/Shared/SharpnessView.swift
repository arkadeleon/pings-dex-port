//
//  SharpnessView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// A sharpness gauge drawn as form `t` draws it: 2 points per unit, red to purple, in the
/// exe's colors, on a dark frame so white and the empty end stay visible.
final class SharpnessView: NSView {
    var sharpness: Sharpness? {
        didSet {
            invalidateIntrinsicContentSize()
            needsDisplay = true
            updateAccessibility()
        }
    }

    /// The gauge's full length in units, so gauges of different lengths line up.
    var maximumLength = 90 {
        didSet { invalidateIntrinsicContentSize() }
    }

    private static let unitWidth: CGFloat = 2
    private static let barHeight: CGFloat = 10
    private static let inset: CGFloat = 2

    /// The exe's `Color.FromArgb` values, red first (method `ᜀ(int ×8)` of form `t`).
    private static let colors = [
        NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1),
        NSColor(srgbRed: 1, green: 146 / 255, blue: 0, alpha: 1),
        NSColor(srgbRed: 1, green: 1, blue: 0, alpha: 1),
        NSColor(srgbRed: 0, green: 211 / 255, blue: 0, alpha: 1),
        NSColor(srgbRed: 0, green: 0, blue: 1, alpha: 1),
        NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1),
        NSColor(srgbRed: 99 / 255, green: 0, blue: 1, alpha: 1),
    ]

    static var colorNames: [String] {
        [
            String(localized: "Red"), String(localized: "Orange"), String(localized: "Yellow"),
            String(localized: "Green"), String(localized: "Blue"), String(localized: "White"),
            String(localized: "Purple"),
        ]
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: CGFloat(maximumLength) * Self.unitWidth + Self.inset * 2, height: Self.barHeight + Self.inset * 2)
    }

    override func draw(_ dirtyRect: NSRect) {
        let frame = NSRect(x: 0, y: 0, width: intrinsicContentSize.width, height: bounds.height)
        NSColor.black.withAlphaComponent(0.75).setFill()
        NSBezierPath(roundedRect: frame, xRadius: 3, yRadius: 3).fill()
        guard let sharpness else { return }
        var x = Self.inset
        for (length, color) in zip(sharpness.segments, Self.colors) where length > 0 {
            color.setFill()
            NSRect(x: x, y: Self.inset, width: CGFloat(length) * Self.unitWidth, height: bounds.height - Self.inset * 2).fill()
            x += CGFloat(length) * Self.unitWidth
        }
    }

    private func updateAccessibility() {
        guard let sharpness else {
            setAccessibilityLabel(nil)
            return
        }
        let parts = zip(Self.colorNames, sharpness.segments).filter { $0.1 > 0 }.map { "\($0.0) \($0.1)" }
        setAccessibilityLabel(String(localized: "Sharpness", table: "Dex") + ": " + parts.joined(separator: ", "))
    }
}
