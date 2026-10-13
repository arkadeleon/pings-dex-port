//
//  PalicoArmorListState.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/13.
//

import Foundation
import Observation

/// The Palico armor list's search and part filter. `AppModel` keeps them, so they survive leaving
/// the module.
///
/// The parts mirror form `u`'s two icon checkboxes; an unchecked one adds `AND Part <> n`.
@Observable
final class PalicoArmorListState {
    var searchText = ""
    var parts = Set(PalicoArmorPart.allCases)
}
