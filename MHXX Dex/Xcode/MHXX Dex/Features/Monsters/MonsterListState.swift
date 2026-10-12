//
//  MonsterListState.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import Foundation
import Observation

/// The monster list's search. `AppModel` keeps it, so it survives leaving the module.
@Observable
final class MonsterListState {
    var searchText = ""
}
