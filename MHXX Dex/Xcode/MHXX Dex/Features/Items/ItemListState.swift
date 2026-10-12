//
//  ItemListState.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import Foundation
import Observation

/// The item list's search and filters. `AppModel` keeps them, so they survive leaving the module.
@Observable
final class ItemListState {
    var searchText = ""
    /// Every rarity starts selected.
    var rarities = Set(Item.rarities)
}
