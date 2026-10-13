//
//  PalicoWeaponListState.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/13.
//

import Foundation
import Observation

/// The Palico weapon list's search and part filter. `AppModel` keeps them, so they survive leaving
/// the module.
///
/// The parts mirror form `g`'s two icon checkboxes; an unchecked one adds `AND Part <> n`.
@Observable
final class PalicoWeaponListState {
    var searchText = ""
    var parts = Set(PalicoWeaponPart.allCases)
}
