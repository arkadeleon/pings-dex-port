//
//  SlotsView.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// Decoration slots as classic Monster Hunter shows them: a circle per slot and a dash per
/// missing one, up to `maximumCount` (default 3).
public final class SlotsView: NSStackView {
    public static let maximumCount = 3

    public var count = 0 {
        didSet { update() }
    }

    public init(count: Int = 0) {
        super.init(frame: .zero)
        orientation = .horizontal
        spacing = 1
        for _ in 0..<Self.maximumCount {
            let imageView = NSImageView()
            imageView.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 9, weight: .bold)
            imageView.contentTintColor = .secondaryLabelColor
            addArrangedSubview(imageView)
        }
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
        self.count = count
        update()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// The slots as text, `◯◯–`, for copying.
    public static func text(_ count: Int) -> String {
        String(repeating: "◯", count: count) + String(repeating: "–", count: max(0, maximumCount - count))
    }

    private func update() {
        for (index, view) in arrangedSubviews.enumerated() {
            (view as? NSImageView)?.image = NSImage(systemSymbolName: index < count ? "circle" : "minus", accessibilityDescription: nil)
        }
        setAccessibilityLabel(String(localized: "\(count) slots", bundle: .module))
    }
}
