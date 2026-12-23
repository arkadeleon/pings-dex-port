//
//  ArmorPart.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/23.
//

import Foundation

/// An armor piece's body part (`DB_Amr.Part`).
public enum ArmorPart: Int, CaseIterable, Hashable, Sendable {
    case head = 1
    case chest
    case arms
    case waist
    case legs

    public var title: String {
        switch self {
        case .head: String(localized: "Head", bundle: .module)
        case .chest: String(localized: "Chest", bundle: .module)
        case .arms: String(localized: "Arms", bundle: .module)
        case .waist: String(localized: "Waist", bundle: .module)
        case .legs: String(localized: "Legs", bundle: .module)
        }
    }

    /// A rarity-1 piece of the part, matching the filter's part icons.
    public var iconName: String {
        String(format: "Amr_%02d01", rawValue)
    }
}
