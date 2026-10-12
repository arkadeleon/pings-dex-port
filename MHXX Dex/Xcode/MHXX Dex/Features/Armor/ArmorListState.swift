//
//  ArmorListState.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import Foundation
import Observation

/// The armor list's search and filters. `AppModel` keeps them, so they survive leaving the module.
///
/// The filters mirror the Windows app's part, class and gender checkboxes plus rarity and slots.
/// Every option starts selected.
@Observable
final class ArmorListState {
    var searchText = ""
    var parts = Set(ArmorPart.allCases)
    var classes = Set(HunterClass.allCases)
    var genders = Set(ArmorGender.allCases)
    var rarities = Set(1...11)
    var slots = Set(0...3)

    var isFiltering: Bool {
        parts.count < ArmorPart.allCases.count || classes.count < HunterClass.allCases.count
            || genders.count < ArmorGender.allCases.count || rarities != Set(1...11) || slots != Set(0...3)
    }

    func resetFilters() {
        parts = Set(ArmorPart.allCases)
        classes = Set(HunterClass.allCases)
        genders = Set(ArmorGender.allCases)
        rarities = Set(1...11)
        slots = Set(0...3)
    }
}
