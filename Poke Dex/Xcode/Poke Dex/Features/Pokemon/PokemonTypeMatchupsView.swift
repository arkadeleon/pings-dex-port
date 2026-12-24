//
//  PokemonTypeMatchupsView.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import DexAppKit

/// Defensive type effectiveness breakdown for a Pokémon, supporting Normal/Inverse rules
/// and optional ability-modified matchups (`DB_PM_AdvVSType`).
@MainActor
final class PokemonTypeMatchupsView: NSView {
    private let ruleControl: NSSegmentedControl
    private let abilityPopUp: NSPopUpButton
    private let rowsStack = NSStackView()

    private var normalMatchups: [PokeType : Double] = [:]
    private var inverseMatchups: [PokeType : Double] = [:]
    private var abilityMatchups: [PokemonDetail.AbilityMatchup] = []
    private var typeNames: [PokeType : String] = [:]

    override init(frame frameRect: NSRect) {
        ruleControl = NSSegmentedControl(
            labels: [
                String(localized: "Normal"),
                String(localized: "Inverse", table: "Dex"),
            ],
            trackingMode: .selectOne,
            target: nil,
            action: nil
        )
        abilityPopUp = NSPopUpButton(frame: .zero, pullsDown: false)

        super.init(frame: frameRect)

        ruleControl.selectedSegment = 0
        ruleControl.controlSize = .small
        ruleControl.target = self
        ruleControl.action = #selector(selectionChanged)

        abilityPopUp.controlSize = .small
        abilityPopUp.target = self
        abilityPopUp.action = #selector(selectionChanged)
        abilityPopUp.isHidden = true

        let controlsBar = NSStackView(views: [ruleControl, abilityPopUp])
        controlsBar.orientation = .horizontal
        controlsBar.alignment = .centerY
        controlsBar.spacing = 10

        rowsStack.orientation = .vertical
        rowsStack.alignment = .leading
        rowsStack.spacing = 6

        let root = NSStackView(views: [controlsBar, rowsStack])
        root.orientation = .vertical
        root.alignment = .leading
        root.spacing = 10
        root.translatesAutoresizingMaskIntoConstraints = false
        addSubview(root)
        NSLayoutConstraint.activate([
            root.topAnchor.constraint(equalTo: topAnchor),
            root.bottomAnchor.constraint(equalTo: bottomAnchor),
            root.leadingAnchor.constraint(equalTo: leadingAnchor),
            root.trailingAnchor.constraint(equalTo: trailingAnchor),
            rowsStack.widthAnchor.constraint(equalTo: root.widthAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(
        normal: [PokeType : Double],
        inverse: [PokeType : Double],
        abilityMatchups: [PokemonDetail.AbilityMatchup],
        typeNames: [PokeType : String]
    ) {
        self.normalMatchups = normal
        self.inverseMatchups = inverse
        self.abilityMatchups = abilityMatchups
        self.typeNames = typeNames

        abilityPopUp.removeAllItems()
        if !abilityMatchups.isEmpty {
            abilityPopUp.addItem(withTitle: String(localized: "Base Matchups"))
            abilityPopUp.lastItem?.tag = -1
            for (index, item) in abilityMatchups.enumerated() {
                abilityPopUp.addItem(withTitle: item.abilityName)
                abilityPopUp.lastItem?.tag = index
            }
            abilityPopUp.selectItem(at: 0)
        }
        rebuildRows()
    }

    @objc private func selectionChanged() {
        rebuildRows()
    }

    private func rebuildRows() {
        let isInverse = ruleControl.selectedSegment == 1
        abilityPopUp.isHidden = isInverse || abilityMatchups.isEmpty

        let activeMatchups: [PokeType : Double]
        if isInverse {
            activeMatchups = inverseMatchups
        } else if let tag = abilityPopUp.selectedItem?.tag, tag >= 0, abilityMatchups.indices.contains(tag) {
            activeMatchups = abilityMatchups[tag].multipliers
        } else {
            activeMatchups = normalMatchups
        }

        for view in rowsStack.arrangedSubviews {
            rowsStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }

        let buckets: [(multiplier: Double, label: String, color: NSColor)] = [
            (4.0, "4×", .systemRed),
            (2.0, "2×", .systemOrange),
            (0.5, "½×", .systemGreen),
            (0.25, "¼×", .systemTeal),
            (0.0, "0×", .secondaryLabelColor),
        ]

        var accessibilityParts: [String] = []
        for bucket in buckets {
            let matchingTypes = PokeType.allCases.filter {
                abs((activeMatchups[$0] ?? 1.0) - bucket.multiplier) < 0.001
            }
            guard !matchingTypes.isEmpty else { continue }

            let rowView = makeBucketRow(label: bucket.label, color: bucket.color, types: matchingTypes)
            rowsStack.addArrangedSubview(rowView)
            rowView.widthAnchor.constraint(equalTo: rowsStack.widthAnchor).isActive = true

            let namesList = matchingTypes.map { typeNames[$0] ?? $0.englishName }.joined(separator: ", ")
            accessibilityParts.append("\(bucket.label): \(namesList)")
        }

        setAccessibilityElement(false)
        rowsStack.setAccessibilityLabel(accessibilityParts.joined(separator: "; "))
    }

    private func makeBucketRow(label: String, color: NSColor, types: [PokeType]) -> NSView {
        let multiplierLabel = NSTextField(labelWithString: label)
        multiplierLabel.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .semibold)
        multiplierLabel.alignment = .right
        multiplierLabel.textColor = color
        multiplierLabel.translatesAutoresizingMaskIntoConstraints = false
        multiplierLabel.widthAnchor.constraint(equalToConstant: 32).isActive = true

        let badgesGrid = makeWrappingBadges(for: types)

        let row = NSStackView(views: [multiplierLabel, badgesGrid])
        row.orientation = .horizontal
        row.alignment = .top
        row.spacing = 10
        return row
    }

    /// Arranges type pills in rows of up to 6 badges so they fit cleanly in any detail pane width.
    private func makeWrappingBadges(for types: [PokeType]) -> NSView {
        let vertical = NSStackView()
        vertical.orientation = .vertical
        vertical.alignment = .leading
        vertical.spacing = 4

        let perRow = 6
        var start = 0
        while start < types.count {
            let end = min(start + perRow, types.count)
            let chunk = types[start..<end]
            let line = NSStackView(views: chunk.map { type in
                let badge = TypeBadgeView()
                badge.configure(type: type, name: typeNames[type] ?? type.englishName)
                return badge
            })
            line.orientation = .horizontal
            line.alignment = .centerY
            line.spacing = 4
            vertical.addArrangedSubview(line)
            start = end
        }
        return vertical
    }
}
