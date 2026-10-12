//
//  WeaponListState.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import Foundation
import Observation

/// The weapon list's filters. `AppModel` keeps them, so they survive leaving the module.
/// Every option starts selected, so nothing is filtered out.
@Observable
final class WeaponListState {
    var rarities = Set(1...11)
    /// Special attack stat IDs; 0 is "No Sp.Atk".
    var specialAttacks = Set(0...9)
    var slots = Set(0...3)
    var fullyUpgradedOnly = false

    var isFiltering: Bool {
        rarities != Set(1...11) || specialAttacks != Set(0...9) || slots != Set(0...3) || fullyUpgradedOnly
    }

    func resetFilters() {
        rarities = Set(1...11)
        specialAttacks = Set(0...9)
        slots = Set(0...3)
        fullyUpgradedOnly = false
    }
}
