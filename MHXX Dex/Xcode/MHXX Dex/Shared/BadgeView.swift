//
//  BadgeView.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import AppKit

/// A small rounded tag next to a detail header's name, such as an item's rarity.
final class BadgeView: NSView {
    private let label = NSTextField(labelWithString: "")

    var text: String {
        get { label.stringValue }
        set {
            label.stringValue = newValue
            setAccessibilityLabel(newValue)
        }
    }

    init(text: String = "") {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 4
        label.font = .systemFont(ofSize: NSFont.smallSystemFontSize, weight: .medium)
        label.textColor = .secondaryLabelColor
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
        ])
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
        self.text = text
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var allowsVibrancy: Bool { true }

    override func updateLayer() {
        layer?.backgroundColor = NSColor.quaternarySystemFill.cgColor
    }

    override var wantsUpdateLayer: Bool { true }

    /// "Rare 5", in the game data's own word for rarity.
    nonisolated static func rarity(_ rarity: Int) -> String {
        "\(String(localized: "Rare", table: "Dex")) \(rarity)"
    }
}

/// Decoration slots as the game shows them: a circle per slot and a dash per missing one,
/// up to 3.
final class SlotsView: NSStackView {
    static let maximumCount = 3

    var count = 0 {
        didSet { update() }
    }

    init(count: Int = 0) {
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
    static func text(_ count: Int) -> String {
        String(repeating: "◯", count: count) + String(repeating: "–", count: max(0, maximumCount - count))
    }

    private func update() {
        for (index, view) in arrangedSubviews.enumerated() {
            (view as? NSImageView)?.image = NSImage(systemSymbolName: index < count ? "circle" : "minus", accessibilityDescription: nil)
        }
        setAccessibilityLabel(String(localized: "\(count) slots"))
    }
}
