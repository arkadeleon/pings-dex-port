//
//  StatusCondition.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import AppKit
import Foundation

/// One of the 5 major non-volatile status conditions rendered in native Retina pills
/// (replacing the exe's 45 `Stat_*_0..8` localized bitmaps).
enum StatusCondition: String, CaseIterable, Hashable, Codable, Sendable {
    case burn = "Burn"
    case freeze = "Freeze"
    case paralyze = "Paralyze"
    case poison = "Poison"
    case sleep = "Sleep"

    /// Localized display name from `Localizable.xcstrings`.
    var title: String {
        switch self {
        case .burn: String(localized: "Burn")
        case .freeze: String(localized: "Freeze")
        case .paralyze: String(localized: "Paralyze")
        case .poison: String(localized: "Poison")
        case .sleep: String(localized: "Sleep")
        }
    }

    /// Official badge color derived from the exe's `Stat_*_0` assets, tuned for crisp contrast.
    var badgeColor: NSColor {
        switch self {
        case .burn:     NSColor(srgbRed: 0.78, green: 0.24, blue: 0.14, alpha: 1) // Burn crimson
        case .freeze:   NSColor(srgbRed: 0.20, green: 0.56, blue: 0.68, alpha: 1) // Freeze cyan
        case .paralyze: NSColor(srgbRed: 0.78, green: 0.54, blue: 0.06, alpha: 1) // Paralyze amber
        case .poison:   NSColor(srgbRed: 0.52, green: 0.24, blue: 0.64, alpha: 1) // Poison purple
        case .sleep:    NSColor(srgbRed: 0.44, green: 0.46, blue: 0.50, alpha: 1) // Sleep slate
        }
    }
}
