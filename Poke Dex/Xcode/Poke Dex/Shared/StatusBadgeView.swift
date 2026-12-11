//
//  StatusBadgeView.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit

/// A native Retina rounded pill displaying a `StatusCondition` (Burn, Freeze, Paralyze,
/// Poison, Sleep) with high-contrast label and VoiceOver accessibility.
@MainActor
final class StatusBadgeView: NSView {
    private let label = NSTextField(labelWithString: "")
    private var currentStatus: StatusCondition?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    convenience init(status: StatusCondition) {
        self.init(frame: .zero)
        configure(status: status)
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
        label.textColor = .white
        label.alignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)

        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 7),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -7),
        ])

        setContentHuggingPriority(.required, for: .horizontal)
        setContentHuggingPriority(.required, for: .vertical)
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
    }

    func configure(status: StatusCondition) {
        currentStatus = status
        let text = status.title
        label.stringValue = text
        setAccessibilityLabel(text)
        needsDisplay = true
    }

    override var allowsVibrancy: Bool { false }
    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        guard let status = currentStatus else {
            layer?.backgroundColor = NSColor.quaternarySystemFill.cgColor
            layer?.borderColor = NSColor.clear.cgColor
            return
        }
        layer?.backgroundColor = status.badgeColor.cgColor
        layer?.borderColor = NSColor.black.withAlphaComponent(0.15).cgColor
    }
}
