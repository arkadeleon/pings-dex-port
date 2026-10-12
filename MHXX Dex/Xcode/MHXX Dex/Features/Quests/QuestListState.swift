//
//  QuestListState.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import Foundation
import Observation

/// The quest list's search and filters. `AppModel` keeps them, so they survive leaving the module.
@Observable
final class QuestListState {
    var searchText = ""
    var filter = QuestFilter()
}
