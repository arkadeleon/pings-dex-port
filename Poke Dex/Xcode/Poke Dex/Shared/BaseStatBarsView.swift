//
//  BaseStatBarsView.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import Foundation

/// One of the 6 core Pokémon stats.
enum PokeStat: Int, CaseIterable, Hashable, Codable, Sendable {
    case hp = 0
    case attack
    case defense
    case spAttack
    case spDefense
    case speed

    var title: String {
        switch self {
        case .hp: String(localized: "HP", table: "Dex")
        case .attack: String(localized: "ATK", table: "Dex")
        case .defense: String(localized: "DEF", table: "Dex")
        case .spAttack: String(localized: "SPATK", table: "Dex")
        case .spDefense: String(localized: "SPDEF", table: "Dex")
        case .speed: String(localized: "SPD", table: "Dex")
        }
    }
}

/// The 6 base stats of a Pokémon form.
struct BaseStats: Equatable, Hashable, Codable, Sendable {
    let hp: Int
    let attack: Int
    let defense: Int
    let spAttack: Int
    let spDefense: Int
    let speed: Int

    var total: Int {
        hp + attack + defense + spAttack + spDefense + speed
    }

    subscript(stat: PokeStat) -> Int {
        switch stat {
        case .hp: hp
        case .attack: attack
        case .defense: defense
        case .spAttack: spAttack
        case .spDefense: spDefense
        case .speed: speed
        }
    }
}

/// Native horizontal bar chart displaying HP / Atk / Def / SpA / SpD / Spe + Total,
/// color-coded by stat tier with monospaced digits and VoiceOver summaries.
@MainActor
final class BaseStatBarsView: NSView {
    private static let maxSingleStat: CGFloat = 255

    private let grid = NSGridView()
    private var nameLabels: [PokeStat : NSTextField] = [:]
    private var valueLabels: [PokeStat : NSTextField] = [:]
    private var barViews: [PokeStat : StatBarView] = [:]
    private let totalTitleLabel = NSTextField(labelWithString: "")
    private let totalValueLabel = NSTextField(labelWithString: "")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    convenience init(stats: BaseStats) {
        self.init(frame: .zero)
        configure(stats: stats)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        grid.rowSpacing = 6
        grid.columnSpacing = 10
        grid.yPlacement = .center
        grid.translatesAutoresizingMaskIntoConstraints = false
        addSubview(grid)

        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: topAnchor),
            grid.bottomAnchor.constraint(equalTo: bottomAnchor),
            grid.leadingAnchor.constraint(equalTo: leadingAnchor),
            grid.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])

        let labelFont = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize, weight: .medium)
        let digitFont = NSFont.monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .medium)

        for stat in PokeStat.allCases {
            let nameLabel = NSTextField(labelWithString: stat.title)
            nameLabel.font = labelFont
            nameLabel.textColor = .secondaryLabelColor
            nameLabel.alignment = .right
            nameLabel.setContentHuggingPriority(.required, for: .horizontal)

            let valueLabel = NSTextField(labelWithString: "0")
            valueLabel.font = digitFont
            valueLabel.textColor = .labelColor
            valueLabel.alignment = .right
            valueLabel.setContentHuggingPriority(.required, for: .horizontal)
            valueLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 32).isActive = true

            let bar = StatBarView()
            bar.heightAnchor.constraint(equalToConstant: 10).isActive = true
            bar.widthAnchor.constraint(greaterThanOrEqualToConstant: 140).isActive = true

            nameLabels[stat] = nameLabel
            valueLabels[stat] = valueLabel
            barViews[stat] = bar
            grid.addRow(with: [nameLabel, valueLabel, bar])
        }

        totalTitleLabel.stringValue = String(localized: "TTL", table: "Dex")
        totalTitleLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize, weight: .semibold)
        totalTitleLabel.textColor = .secondaryLabelColor
        totalTitleLabel.alignment = .right

        totalValueLabel.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .semibold)
        totalValueLabel.textColor = .labelColor
        totalValueLabel.alignment = .right

        let spacer = NSView()
        grid.addRow(with: [totalTitleLabel, totalValueLabel, spacer])

        grid.column(at: 0).xPlacement = .trailing
        grid.column(at: 1).xPlacement = .trailing
        grid.column(at: 2).xPlacement = .fill

        setAccessibilityElement(true)
        setAccessibilityRole(.group)
    }

    func configure(stats: BaseStats) {
        var voiceOverParts: [String] = []
        for stat in PokeStat.allCases {
            let value = stats[stat]
            let title = stat.title
            nameLabels[stat]?.stringValue = title
            valueLabels[stat]?.stringValue = "\(value)"
            let fraction = min(max(CGFloat(value) / Self.maxSingleStat, 0), 1)
            barViews[stat]?.configure(fraction: fraction, color: Self.tierColor(for: value))
            voiceOverParts.append("\(title) \(value)")
        }
        let totalTitle = String(localized: "TTL", table: "Dex")
        totalTitleLabel.stringValue = totalTitle
        totalValueLabel.stringValue = "\(stats.total)"
        voiceOverParts.append("\(totalTitle) \(stats.total)")
        setAccessibilityLabel(voiceOverParts.joined(separator: ", "))
    }

    private static func tierColor(for value: Int) -> NSColor {
        switch value {
        case ..<50:  NSColor(srgbRed: 0.90, green: 0.30, blue: 0.24, alpha: 1) // Low (red)
        case ..<80:  NSColor(srgbRed: 0.94, green: 0.56, blue: 0.20, alpha: 1) // Below avg (orange)
        case ..<100: NSColor(srgbRed: 0.86, green: 0.74, blue: 0.16, alpha: 1) // Average (amber)
        case ..<120: NSColor(srgbRed: 0.36, green: 0.74, blue: 0.32, alpha: 1) // Good (green)
        case ..<150: NSColor(srgbRed: 0.16, green: 0.68, blue: 0.66, alpha: 1) // Great (teal)
        default:     NSColor(srgbRed: 0.24, green: 0.54, blue: 0.92, alpha: 1) // Exceptional (blue)
        }
    }
}

@MainActor
private final class StatBarView: NSView {
    private let fillView = NSView()
    private var fillWidthConstraint: NSLayoutConstraint?
    private var fillColor: NSColor = .controlAccentColor

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = 5

        fillView.wantsLayer = true
        fillView.layer?.cornerRadius = 5
        fillView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(fillView)

        NSLayoutConstraint.activate([
            fillView.topAnchor.constraint(equalTo: topAnchor),
            fillView.bottomAnchor.constraint(equalTo: bottomAnchor),
            fillView.leadingAnchor.constraint(equalTo: leadingAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(fraction: CGFloat, color: NSColor) {
        fillColor = color
        fillWidthConstraint?.isActive = false
        let constraint = fillView.widthAnchor.constraint(equalTo: widthAnchor, multiplier: max(fraction, 0.001))
        constraint.isActive = true
        fillWidthConstraint = constraint
        fillView.layer?.backgroundColor = color.cgColor
        needsDisplay = true
    }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.backgroundColor = NSColor.quaternarySystemFill.cgColor
        fillView.layer?.backgroundColor = fillColor.cgColor
    }
}
