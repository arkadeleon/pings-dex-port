//
//  LocationListState.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import Foundation
import Observation

/// The location list's search and the gathering filter. `AppModel` keeps them, so they survive
/// leaving the module. Like the Windows app's combo boxes, the filter stays when another location
/// is picked.
@Observable
final class LocationListState {
    var searchText = ""
    var gatheringFilter = GatheringFilter()
}
