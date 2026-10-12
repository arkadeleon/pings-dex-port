//
//  JewelListState.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import Foundation
import Observation

/// The decoration list's search and filter. `AppModel` keeps them, so they survive leaving the module.
@Observable
final class JewelListState {
    var searchText = ""
    /// Every slot count starts selected.
    var slots = Set(1...3)
}
