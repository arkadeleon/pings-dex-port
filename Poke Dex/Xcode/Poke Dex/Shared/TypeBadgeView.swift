//
//  TypeBadgeView.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit

/// A native Retina rounded pill displaying a single `PokeType` with its official color,
/// automatic WCAG-friendly text contrast, and VoiceOver label.
@MainActor
final class TypeBadgeView: NSView {
    private let label = NSTextField(labelWithString: "")
    private var currentType: PokeType?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    convenience init(type: PokeType, name: String? = nil) {
        self.init(frame: .zero)
        configure(type: type, name: name)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        wantsLayer = true
        layer?.cornerRadius = 4
        layer?.borderWidth = 0.5

        label.font = .systemFont(ofSize: NSFont.smallSystemFontSize, weight: .semibold)
        label.alignment = .center
        label.lineBreakMode = .byTruncatingTail
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)

        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 7),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -7),
            widthAnchor.constraint(greaterThanOrEqualToConstant: 52),
        ])

        setContentHuggingPriority(.required, for: .horizontal)
        setContentHuggingPriority(.required, for: .vertical)
        setContentCompressionResistancePriority(.required, for: .horizontal)
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
    }

    func configure(type: PokeType, name: String? = nil) {
        currentType = type
        let displayName = name ?? type.englishName
        label.stringValue = displayName
        label.textColor = type.foregroundColor
        setAccessibilityLabel(displayName)
        needsDisplay = true
    }

    override var allowsVibrancy: Bool { false }
    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        guard let type = currentType else {
            layer?.backgroundColor = NSColor.quaternarySystemFill.cgColor
            layer?.borderColor = NSColor.clear.cgColor
            return
        }
        layer?.backgroundColor = type.badgeColor.cgColor
        layer?.borderColor = NSColor.black.withAlphaComponent(0.15).cgColor
    }
}

/// Displays 1 or 2 `TypeBadgeView` pills side-by-side (reusable in `NSTableView` cells and detail headers).
@MainActor
final class TypeBadgePairView: NSView {
    private let stack = NSStackView()
    private let primaryBadge = TypeBadgeView()
    private let secondaryBadge = TypeBadgeView()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.addArrangedSubview(primaryBadge)
        stack.addArrangedSubview(secondaryBadge)
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(primary: PokeType?, secondary: PokeType? = nil, names: [PokeType : String] = [:]) {
        if let primary {
            primaryBadge.isHidden = false
            primaryBadge.configure(type: primary, name: names[primary])
        } else {
            primaryBadge.isHidden = true
        }

        if let secondary, secondary != primary {
            secondaryBadge.isHidden = false
            secondaryBadge.configure(type: secondary, name: names[secondary])
        } else {
            secondaryBadge.isHidden = true
        }
    }
}
