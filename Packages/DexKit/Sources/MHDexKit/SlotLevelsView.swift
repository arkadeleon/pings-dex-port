//
//  SlotLevelsView.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit

/// Tiered decoration slots used in modern Monster Hunter titles (e.g. Rise / Sunbreak):
/// up to three standard slots of level 1–4, plus an optional Rampage decoration slot of level 1–3.
public struct SlotLevels: Hashable, Sendable {
    public let slot1: Int
    public let slot2: Int
    public let slot3: Int
    public let rampage: Int

    public var slots: [Int] {
        [slot1, slot2, slot3]
    }

    public var isEmpty: Bool {
        slot1 == 0 && slot2 == 0 && slot3 == 0 && rampage == 0
    }

    /// Packs slot levels into an integer for descending-priority table sorting.
    public var sortKey: Int {
        slot1 * 1000 + slot2 * 100 + slot3 * 10 + rampage
    }

    /// Plain-text representation for copying and accessibility, such as `"4-2-–"` or `"3-1-– · R2"`.
    public var text: String {
        let standard = slots.map { $0 > 0 ? String($0) : "–" }.joined(separator: "-")
        if rampage > 0 {
            return "\(standard) · R\(rampage)"
        }
        return isEmpty ? "–" : standard
    }

    public init(_ slot1: Int, _ slot2: Int, _ slot3: Int, rampage: Int = 0) {
        self.slot1 = slot1
        self.slot2 = slot2
        self.slot3 = slot3
        self.rampage = rampage
    }
}

/// Renders tiered decoration slots (levels 1–4) as numbered circle SF Symbols, with an optional
/// tinted Rampage slot badge (levels 1–3) for weapons.
public final class SlotLevelsView: NSStackView {
    public var slotLevels: SlotLevels {
        didSet { update() }
    }

    private let standardViews: [NSImageView]
    private let rampageDivider = NSTextField(labelWithString: "·")
    private let rampageView = NSImageView()

    public init(slotLevels: SlotLevels = SlotLevels(0, 0, 0)) {
        self.slotLevels = slotLevels
        let symbolConfig = NSImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
        var views: [NSImageView] = []
        for _ in 0..<3 {
            let imageView = NSImageView()
            imageView.symbolConfiguration = symbolConfig
            imageView.contentTintColor = .secondaryLabelColor
            views.append(imageView)
        }
        self.standardViews = views

        super.init(frame: .zero)
        orientation = .horizontal
        alignment = .centerY
        spacing = 2

        for imageView in standardViews {
            addArrangedSubview(imageView)
        }

        rampageDivider.font = .systemFont(ofSize: 11, weight: .medium)
        rampageDivider.textColor = .tertiaryLabelColor
        addArrangedSubview(rampageDivider)

        rampageView.symbolConfiguration = symbolConfig
        rampageView.contentTintColor = .systemPurple
        addArrangedSubview(rampageView)

        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
        update()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func update() {
        for (level, imageView) in zip(slotLevels.slots, standardViews) {
            if (1...4).contains(level) {
                imageView.image = NSImage(systemSymbolName: "\(level).circle", accessibilityDescription: nil)
                imageView.contentTintColor = .labelColor
            } else {
                imageView.image = NSImage(systemSymbolName: "minus", accessibilityDescription: nil)
                imageView.contentTintColor = .tertiaryLabelColor
            }
        }

        let hasRampage = (1...3).contains(slotLevels.rampage)
        rampageDivider.isHidden = !hasRampage
        rampageView.isHidden = !hasRampage
        if hasRampage {
            rampageView.image = NSImage(systemSymbolName: "\(slotLevels.rampage).square.fill", accessibilityDescription: nil)
        }

        setAccessibilityLabel(slotLevels.text)
        toolTip = slotLevels.text
    }
}

/// A table cell displaying tiered decoration slots and an optional Rampage slot.
public final class SlotLevelsCellView: NSTableCellView {
    public static let identifier = NSUserInterfaceItemIdentifier("SlotLevelsCell")
    public let slotLevelsView = SlotLevelsView()

    public init() {
        super.init(frame: .zero)
        identifier = Self.identifier
        slotLevelsView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(slotLevelsView)
        NSLayoutConstraint.activate([
            slotLevelsView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            slotLevelsView.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
