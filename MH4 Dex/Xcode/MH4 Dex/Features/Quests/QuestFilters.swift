//
//  QuestFilters.swift
//  MH4 Dex
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation

/// Constant IDs and range mappings for MH4 quest filtering.
enum QuestFilterRules {
    /// Synthetic `"Minions"` option (`-1`) in the monster filter.
    static let minions = -1
    /// `Remobra` (`20`) is the last small monster; `21` (`Seltas`) is the first large monster.
    static let lastSmallMonsterID = 20

    /// Level group (`ID_Qst_Lv`) → covered `Qst_Lv_ID` range (`12–35`).
    static let levelRanges: [Int : ClosedRange<Int>] = [
        1 : 12...17,
        4 : 21...27,
        5 : 21...23,
        6 : 24...27,
        8 : 29...35,
        9 : 29...31,
        10 : 32...35,
    ]

    static func has(monster id: Int, in quest: Quest) -> Bool {
        if id == minions {
            return quest.monsterIDs.prefix(4).contains { (1...lastSmallMonsterID).contains($0) }
        }
        return quest.monsterIDs.contains(id)
    }
}

/// The quest list's filters: key/urgent toggle, plus level group, type, location and monster pickers.
@MainActor
final class QuestFilters {
    /// Key and urgent quests (`Qst_Key_ID` 1 or 2).
    let key = FilterGroup(
        title: String(localized: "Key", table: "Dex"),
        kind: .toggle,
        options: [FilterGroup.Option(value: 1, title: String(localized: "Key", table: "Dex"))],
        sortsByName: false
    )
    /// `ID_Qst_Lv` groups (Caravan / G. Hall / DLC and their Low/High sub-ranges).
    let level = FilterGroup(title: String(localized: "Level", table: "Dex"), kind: .popUp, options: [], sortsByName: false)
    let type = FilterGroup(title: String(localized: "TypeLabel", table: "Dex"), kind: .popUp, options: [], sortsByName: true)
    let location = FilterGroup(title: String(localized: "Location", table: "Dex"), kind: .popUp, options: [], sortsByName: true)
    let monster = FilterGroup(title: String(localized: "Monster", table: "Dex"), kind: .popUp, options: [], sortsByName: true)

    var groups: [FilterGroup] {
        [key, level, type, location, monster]
    }

    func matches(_ quest: Quest) -> Bool {
        key.matches(quest.keyID == 1 || quest.keyID == 2 ? 1 : 0)
            && level.selection.allSatisfy { QuestFilterRules.levelRanges[$0]?.contains(quest.levelID) ?? false }
            && type.matches(quest.typeID)
            && location.matches(quest.locationID)
            && monster.selection.allSatisfy { QuestFilterRules.has(monster: $0, in: quest) }
    }

    func setOptions(_ options: QuestFilterOptions) {
        level.options = options.levels
        type.options = options.types
        location.options = options.locations
        monster.options = options.monsters
    }
}

/// Localized filter options loaded from `ID_Qst_Lv`, `ID_Qst_Type`, `ID_Loc_Name` and `ID_Mon_Name`.
struct QuestFilterOptions: Sendable {
    var levels: [FilterGroup.Option]
    var types: [FilterGroup.Option]
    var locations: [FilterGroup.Option]
    var monsters: [FilterGroup.Option]
}
