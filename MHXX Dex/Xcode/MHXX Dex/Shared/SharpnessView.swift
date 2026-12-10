//
//  SharpnessView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// A melee weapon's sharpness gauge.
nonisolated struct Sharpness: Hashable, Sendable {
    /// Lengths of red, orange, yellow, green, blue, white and purple, in game units.
    let segments: [Int]

    var isEmpty: Bool {
        segments.allSatisfy { $0 == 0 }
    }

    var length: Int {
        segments.reduce(0, +)
    }

    init(segments: [Int]) {
        self.segments = segments
    }

    /// A Palico weapon's sharpness, one color (`Sharp_ID` 1 red … 7 purple) that forms `g` and
    /// `o` draw as a 35-pixel bar.
    init(level: Int, length: Int = Sharpness.levelLength) {
        segments = (1...7).map { $0 == level ? length : 0 }
    }

    static let levelLength = 35

    /// Decodes `DB_Wpn.Sharp`: seven two-digit lengths, purple first and red last.
    init?(code: String) {
        let digits = Array(code)
        guard digits.count == 14 else { return nil }
        var segments: [Int] = []
        for start in stride(from: 12, through: 0, by: -2) {
            guard let value = Int(String(digits[start..<start + 2])) else { return nil }
            segments.append(value)
        }
        self.segments = segments
    }

    /// The gauge without `units` from its sharp end, as the data layer derives the lower
    /// Handicraft levels: from purple down, each color loses what's left to remove.
    func trimmed(by units: Int) -> Sharpness {
        var remaining = units
        var segments = segments
        for index in segments.indices.reversed() {
            let kept = max(0, segments[index] - remaining)
            remaining = max(0, remaining - segments[index])
            segments[index] = kept
        }
        return Sharpness(segments: segments)
    }
}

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

    static let defaultMaximumLength = 90

    /// The gauge's full length in units, so gauges of different lengths line up.
    var maximumLength = SharpnessView.defaultMaximumLength {
        didSet { invalidateIntrinsicContentSize() }
    }

    /// Points per unit: 2 as the exe draws it, 1 in a list.
    var unitWidth: CGFloat = 2 {
        didSet { invalidateIntrinsicContentSize() }
    }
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

    nonisolated static var colorNames: [String] {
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
        NSSize(width: CGFloat(maximumLength) * unitWidth + Self.inset * 2, height: Self.barHeight + Self.inset * 2)
    }

    override func draw(_ dirtyRect: NSRect) {
        let frame = NSRect(x: 0, y: 0, width: intrinsicContentSize.width, height: Self.barHeight + Self.inset * 2)
        NSColor.black.withAlphaComponent(0.75).setFill()
        NSBezierPath(roundedRect: frame, xRadius: 3, yRadius: 3).fill()
        guard let sharpness else { return }
        var x = Self.inset
        var drewSegment = false
        for (length, color) in zip(sharpness.segments, Self.colors) where length > 0 {
            let width = CGFloat(length) * unitWidth
            color.setFill()
            NSRect(x: x, y: Self.inset, width: width, height: Self.barHeight).fill()
            // Separate adjacent colors with a subtle hairline so segment boundaries stay visible
            // without relying on color perception alone.
            if drewSegment {
                NSColor.black.withAlphaComponent(0.45).setFill()
                NSRect(x: x, y: Self.inset, width: 1, height: Self.barHeight).fill()
            }
            drewSegment = true
            x += width
        }
    }

    private func updateAccessibility() {
        let summary = sharpness.map(Self.description(of:))
        setAccessibilityLabel(summary.map { String(localized: "Sharpness", table: "Dex") + ": " + $0 })
        toolTip = summary
    }

    /// The colors' lengths in words, such as "Red 12, Orange 6", for VoiceOver and copying.
    nonisolated static func description(of sharpness: Sharpness) -> String {
        zip(colorNames, sharpness.segments).filter { $0.1 > 0 }.map { "\($0.0) \($0.1)" }.joined(separator: ", ")
    }
}

/// A table cell showing a sharpness gauge at 1 point per unit.
final class SharpnessCellView: NSTableCellView {
    static let identifier = NSUserInterfaceItemIdentifier("SharpnessCell")
    let sharpnessView = SharpnessView()

    init() {
        super.init(frame: .zero)
        identifier = Self.identifier
        sharpnessView.unitWidth = 1
        sharpnessView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(sharpnessView)
        NSLayoutConstraint.activate([
            sharpnessView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            sharpnessView.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
