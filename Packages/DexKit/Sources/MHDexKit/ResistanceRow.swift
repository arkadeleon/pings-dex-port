//
//  ResistanceRow.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/10/18.
//

import AppKit
import DexAppKit

/// Monster Hunter elemental resistance shading: a ramp from −7 (red) to +7 (green), with 0
/// left unshaded so it remains legible in both light and dark appearances.
public enum ResistanceShade {
    private static let ramp: [DexColor] = [
        DexColor(249, 92, 123), DexColor(254, 140, 127), DexColor(252, 170, 127), DexColor(255, 195, 127),
        DexColor(255, 255, 104), DexColor(255, 235, 150), DexColor(255, 246, 204),
        .white,
        DexColor(229, 255, 229), DexColor(203, 255, 203), DexColor(172, 255, 172), DexColor(140, 214, 137),
        DexColor(108, 184, 105), DexColor(46, 163, 49), DexColor(35, 144, 38),
    ]

    public static func style(for value: Int) -> TableCellStyle? {
        guard value != 0, (-7...7).contains(value) else { return nil }
        return TableCellStyle(background: ramp[value + 7], textColor: .black)
    }

    /// Palico armor resistance shading: the same ramp, clamping −12…−7 to reddest and 7…10 to greenest.
    public static func palicoStyle(for value: Int) -> TableCellStyle? {
        guard value != 0, (-12...10).contains(value) else { return nil }
        return TableCellStyle(background: ramp[min(max(value, -7), 7) + 7], textColor: .black)
    }

    /// The five elements' icons, in the resistance columns' order.
    public static let iconNames = ["Stat_01", "Stat_02", "Stat_03", "Stat_04", "Stat_05"]

    public static var titles: [String] {
        [
            String(localized: "Fire", bundle: .module),
            String(localized: "Water", bundle: .module),
            String(localized: "Thunder", bundle: .module),
            String(localized: "Ice", bundle: .module),
            String(localized: "Dragon", bundle: .module),
        ]
    }
}

public extension ResistanceShade {
    /// The five elemental resistances as a horizontal row of icons and shaded values.
    @MainActor
    static func row(_ resistances: [Int], style: (Int) -> TableCellStyle? = style(for:)) -> NSView {
        let items = zip(iconNames, resistances).enumerated().map { index, element -> NSView in
            let icon = PixelImageView()
            icon.image = NSImage(named: element.0)
            let value = ShadedValueView(text: NumberText.signedOrDash(element.1), style: style(element.1))
            let item = NSStackView(views: [icon, value])
            item.spacing = 3
            item.setAccessibilityElement(true)
            item.setAccessibilityRole(.staticText)
            item.setAccessibilityLabel("\(titles[index]) \(NumberText.signedOrDash(element.1))")
            NSLayoutConstraint.activate([
                icon.widthAnchor.constraint(equalToConstant: 16),
                icon.heightAnchor.constraint(equalToConstant: 16),
            ])
            return item
        }
        let row = NSStackView(views: items)
        row.spacing = 10
        return row
    }
}
