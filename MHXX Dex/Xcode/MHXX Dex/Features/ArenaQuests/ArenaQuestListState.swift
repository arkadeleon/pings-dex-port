//
//  ArenaQuestListState.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import Foundation
import Observation

/// The arena quest list's search and the gear set shown in the detail. `AppModel` keeps them,
/// so they survive leaving the module.
@Observable
final class ArenaQuestListState {
    var searchText = ""
    var gearSet: ArenaGearSet = .a
}
