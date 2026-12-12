//
//  SharpnessView.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// A melee weapon's sharpness gauge.
public struct Sharpness: Hashable, Sendable {
    /// Lengths of red, orange, yellow, green, blue, white and purple, in game units.
    public let segments: [Int]

    public var isEmpty: Bool {
        segments.allSatisfy { $0 == 0 }
    }

    public var length: Int {
        segments.reduce(0, +)
    }

    public init(segments: [Int]) {
        self.segments = segments
    }

    /// A Palico weapon's sharpness, one color (`Sharp_ID` 1 red … 7 purple) drawn as a
    /// fixed-length bar.
    public init(level: Int, length: Int = Sharpness.levelLength) {
        segments = (1...7).map { $0 == level ? length : 0 }
    }

    public static let levelLength = 35

    /// Decodes a 14-digit sharpness code (`DB_Wpn.Sharp`): seven two-digit lengths,
    /// purple first and red last.
    public init?(code: String) {
        let digits = Array(code)
        guard digits.count == 14 else { return nil }
        var segments: [Int] = []
        for start in stride(from: 12, through: 0, by: -2) {
            guard let value = Int(String(digits[start..<start + 2])) else { return nil }
            segments.append(value)
        }
        self.segments = segments
    }

    /// The gauge without `units` from its sharp end, used to derive lower Handicraft levels:
    /// from purple down, each color loses what's left to remove.
    public func trimmed(by units: Int) -> Sharpness {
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

/// A sharpness gauge drawn red to purple in the original Ping's Dex colors, on a dark frame
/// so white and the empty end stay visible.
public final class SharpnessView: NSView {
    public var sharpness: Sharpness? {
        didSet {
            invalidateIntrinsicContentSize()
            needsDisplay = true
            updateAccessibility()
        }
    }

    public nonisolated static let defaultMaximumLength = 90

    /// The gauge's full length in units, so gauges of different lengths line up.
    public var maximumLength = SharpnessView.defaultMaximumLength {
        didSet { invalidateIntrinsicContentSize() }
    }

    /// Points per unit: 2 in detail views, 1 in lists.
    public var unitWidth: CGFloat = 2 {
        didSet { invalidateIntrinsicContentSize() }
    }

    private static let barHeight: CGFloat = 10
    private static let inset: CGFloat = 2

    private static let colors = [
        NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1),
        NSColor(srgbRed: 1, green: 146 / 255, blue: 0, alpha: 1),
        NSColor(srgbRed: 1, green: 1, blue: 0, alpha: 1),
        NSColor(srgbRed: 0, green: 211 / 255, blue: 0, alpha: 1),
        NSColor(srgbRed: 0, green: 0, blue: 1, alpha: 1),
        NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1),
        NSColor(srgbRed: 99 / 255, green: 0, blue: 1, alpha: 1),
    ]

    public nonisolated static var colorNames: [String] {
        [
            String(localized: "Red", bundle: .module), String(localized: "Orange", bundle: .module), String(localized: "Yellow", bundle: .module),
            String(localized: "Green", bundle: .module), String(localized: "Blue", bundle: .module), String(localized: "White", bundle: .module),
            String(localized: "Purple", bundle: .module),
        ]
    }

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override var intrinsicContentSize: NSSize {
        NSSize(width: CGFloat(maximumLength) * unitWidth + Self.inset * 2, height: Self.barHeight + Self.inset * 2)
    }

    public override func draw(_ dirtyRect: NSRect) {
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
        setAccessibilityLabel(summary.map { String(localized: "Sharpness", bundle: .module) + ": " + $0 })
        toolTip = summary
    }

    /// The colors' lengths in words, such as "Red 12, Orange 6", for VoiceOver and copying.
    public nonisolated static func description(of sharpness: Sharpness) -> String {
        zip(colorNames, sharpness.segments).filter { $0.1 > 0 }.map { "\($0.0) \($0.1)" }.joined(separator: ", ")
    }
}

/// A table cell showing a sharpness gauge at 1 point per unit.
public final class SharpnessCellView: NSTableCellView {
    public static let identifier = NSUserInterfaceItemIdentifier("SharpnessCell")
    public let sharpnessView = SharpnessView()

    public init() {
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
