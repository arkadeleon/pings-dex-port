//
//  QuestFilters.swift
//  MHR Dex
//
//  Created by Leon Li on 2026/12/24.
//

import DexAppKit
import Foundation

/// The quest list's filters: quest category (Village / Hub / DLC), Key/Urgent toggle,
/// specific star level, quest type, location, and monster.
@MainActor
final class QuestFilters {
    /// `ID_Qst_Lv` group IDs 1, 3, 6 (`Village`, `G. Hall`, `DLC`).
    let category = FilterGroup(
        title: String(localized: "Category", table: "Dex"),
        kind: .checkboxes,
        options: [
            FilterGroup.Option(value: 1, title: "Village"),
            FilterGroup.Option(value: 3, title: "G. Hall"),
            FilterGroup.Option(value: 6, title: "DLC"),
        ],
        sortsByName: false
    )
    let key = FilterGroup(
        title: String(localized: "Key", table: "Dex"),
        kind: .toggle,
        options: [FilterGroup.Option(value: 1, title: String(localized: "Key", table: "Dex"))],
        sortsByName: false
    )
    let level = FilterGroup(title: String(localized: "Level", table: "Dex"), kind: .popUp, options: [], sortsByName: false)
    let type = FilterGroup(title: String(localized: "TypeLabel", table: "Dex"), kind: .popUp, options: [], sortsByName: true)
    let location = FilterGroup(title: String(localized: "Location", table: "Dex"), kind: .popUp, options: [], sortsByName: true)
    let monster = FilterGroup(title: String(localized: "Monster", table: "Dex"), kind: .popUp, options: [], sortsByName: true)

    var groups: [FilterGroup] {
        [category, key, level, type, location, monster]
    }

    func matches(_ quest: Quest) -> Bool {
        category.selection.contains { QuestFilterQuery.categoryRanges[$0]?.contains(quest.levelID) ?? false }
            && key.matches(quest.isKeyOrUrgent ? 1 : 0)
            && level.matches(quest.levelID)
            && type.matches(quest.typeID)
            && location.matches(quest.locationID)
            && monster.selection.allSatisfy { QuestFilterQuery.has(monster: $0, in: quest) }
    }

    func setOptions(_ options: QuestFilterOptions) {
        category.options = options.categories
        level.options = options.levels
        type.options = options.types
        location.options = options.locations
        monster.options = options.monsters
    }
}

/// Localized option lists for `QuestFilters`.
struct QuestFilterOptions: Sendable {
    var categories: [FilterGroup.Option]
    var levels: [FilterGroup.Option]
    var types: [FilterGroup.Option]
    var locations: [FilterGroup.Option]
    var monsters: [FilterGroup.Option]
}

/// Queries and lookup tables for `QuestFilters`.
enum QuestFilterQuery {
    /// The "Minions" virtual option matching small monsters (1…26) in target slots.
    static let minions = -1
    /// Small monsters are IDs 1…26; large monsters begin at 27 (Great Izuchi).
    static let lastSmallMonsterID = 26

    /// `ID_Qst_Lv` category ID → the individual `Qst_Lv_ID` range it covers.
    static let categoryRanges: [Int : ClosedRange<Int>] = [
        1: 9...14,
        3: 15...22,
        6: 23...30,
    ]

    static func has(monster id: Int, in quest: Quest) -> Bool {
        if id == minions {
            return quest.monsterIDs.prefix(QuestQuery.targetSlotCount).contains { (1...lastSmallMonsterID).contains($0) }
        }
        return quest.monsterIDs.contains(id)
    }

    static func load(in database: Database, language: GameLanguage) async throws(DatabaseError) -> QuestFilterOptions {
        func options(_ sql: String, icon: ((Int) -> String)? = nil) async throws(DatabaseError) -> [FilterGroup.Option] {
            try await database.rows(sql).map { row throws(DatabaseError) in
                let id = try row.int("ID")
                return FilterGroup.Option(value: id, title: try row.string("Name"), iconName: icon?(id))
            }
        }

        var monsters = try await options(
            "SELECT Mon_ID AS ID, \(language.column("Mon_Name_")) AS Name FROM ID_Mon_Name WHERE Mon_ID = 0 OR Mon_ID > \(lastSmallMonsterID) ORDER BY Mon_ID",
            icon: { String(format: "Mon_S_%03d", $0) }
        )
        monsters.insert(
            FilterGroup.Option(value: minions, title: String(localized: "Minions", table: "Dex")),
            at: min(1, monsters.count)
        )

        return QuestFilterOptions(
            categories: try await options(
                "SELECT Qst_Lv_ID AS ID, \(language.column("Qst_Lv_")) AS Name FROM ID_Qst_Lv WHERE Qst_Lv_ID IN (1, 3, 6) ORDER BY Qst_Lv_ID"
            ),
            levels: try await options(
                "SELECT Qst_Lv_ID AS ID, \(language.column("Qst_Lv_")) AS Name FROM ID_Qst_Lv WHERE Qst_Lv_ID BETWEEN 9 AND 30 ORDER BY Qst_Lv_ID"
            ),
            types: try await options(
                "SELECT Qst_Type_ID AS ID, \(language.column("Qst_Type_")) AS Name FROM ID_Qst_Type WHERE Qst_Type_ID > 0 ORDER BY Qst_Type_ID",
                icon: { "QstType_\($0)" }
            ),
            locations: try await options(
                "SELECT Loc_ID AS ID, \(language.column("Loc_Name_")) AS Name FROM ID_Loc_Name WHERE Loc_ID > 0 ORDER BY Loc_ID"
            ),
            monsters: monsters
        )
    }
}
