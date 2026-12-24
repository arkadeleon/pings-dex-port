//
//  QuestFilters.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/17.
//

import DexAppKit
import Foundation

/// The quest list's filter: form `c`'s 7 quest-board icon boxes, Talk and Key, and its four
/// checkbox + combo pairs, with the meaning of the WHERE clauses its method `ᜁ` builds.
@MainActor
final class QuestFilters {
    /// The exe's board icon boxes: an unchecked one adds `AND QstIcon <> n`. The icons have no
    /// names in the data, so the titles only number them.
    let board = FilterGroup(
        title: String(localized: "Quest Board"),
        kind: .checkboxes,
        options: (1...7).map { FilterGroup.Option(value: $0, title: String(localized: "Quest Board \($0)"), iconName: "QstIcon_\($0)", isTitleHidden: true) },
        sortsByName: false
    )
    /// The exe's Talk box: `AND QstTalk = 1`.
    let talk = FilterGroup(
        title: String(localized: "Starts from a Conversation"),
        kind: .toggle,
        options: [FilterGroup.Option(value: 1, title: String(localized: "Starts from a Conversation"), iconName: "QstIcon_8")],
        sortsByName: false
    )
    /// The exe's Key box: `AND (Qst_Key_ID = 1 OR Qst_Key_ID = 2)`, key and urgent quests.
    let key = FilterGroup(
        title: String(localized: "Key", table: "Dex"),
        kind: .toggle,
        options: [FilterGroup.Option(value: 1, title: String(localized: "Key", table: "Dex"))],
        sortsByName: false
    )
    /// `ID_Qst_Lv` 1–12, groups such as "Village Low (1★-6★)" that each cover a range of
    /// `Qst_Lv_ID` (`levelRanges`).
    let level = FilterGroup(title: String(localized: "Level", table: "Dex"), kind: .popUp, options: [], sortsByName: false)
    /// `AND Qst_Type_ID = n`.
    let type = FilterGroup(title: String(localized: "TypeLabel", table: "Dex"), kind: .popUp, options: [], sortsByName: true)
    /// Locations 1–27. 1–4 match only their day and night variants (`locationRanges`), since
    /// no quest uses the plain ones; the others add `AND Loc_ID = n`.
    let location = FilterGroup(title: String(localized: "Location", table: "Dex"), kind: .popUp, options: [], sortsByName: true)
    /// "Deliver" (0), "Minions" (`minions`) and the large monsters 37–130, matched against
    /// every monster slot; "Minions" matches a small monster in slots 1–5.
    let monster = FilterGroup(title: String(localized: "Monster", table: "Dex"), kind: .popUp, options: [], sortsByName: true)

    var groups: [FilterGroup] {
        [board, talk, key, level, type, location, monster]
    }

    /// The exe's "Minions" row (−1) in the monster combo.
    nonisolated static let minions = -1
    /// The last small monster (`ᜈ.᜖` in the exe). The monster combo leaves out 1–36, and
    /// "Minions" matches them in slots 1–5.
    nonisolated static let lastSmallMonsterID = 36

    /// Level group → the `Qst_Lv_ID` range it covers, from the exe's `BETWEEN` clauses.
    nonisolated static let levelRanges: [Int : ClosedRange<Int>] = [
        1: 13...22, 2: 13...18, 3: 19...22,
        4: 23...34, 5: 23...25, 6: 26...29, 7: 30...33, 8: 34...34,
        9: 35...45, 10: 35...37, 11: 38...41, 12: 42...45,
    ]

    /// Locations 1–4 → their day and night variants.
    nonisolated static let locationRanges: [Int : ClosedRange<Int>] = [
        1: 28...29, 2: 30...31, 3: 32...33, 4: 34...35,
    ]

    func matches(_ quest: Quest) -> Bool {
        board.matches(quest.boardIcon)
            && talk.matches(quest.isTalk ? 1 : 0)
            && key.matches(quest.keyID == 1 || quest.keyID == 2 ? 1 : 0)
            && level.selection.allSatisfy { Self.levelRanges[$0]?.contains(quest.levelID) ?? false }
            && type.matches(quest.typeID)
            && location.selection.allSatisfy { (Self.locationRanges[$0] ?? $0...$0).contains(quest.locationID) }
            && monster.selection.allSatisfy { Self.has(monster: $0, quest) }
    }

    private static func has(monster id: Int, _ quest: Quest) -> Bool {
        if id == minions {
            return quest.monsterIDs.prefix(5).contains { (1...lastSmallMonsterID).contains($0) }
        }
        return quest.monsterIDs.contains(id)
    }

    func setOptions(_ options: QuestFilterOptions) {
        level.options = options.levels
        type.options = options.types
        location.options = options.locations
        monster.options = options.monsters
    }
}

/// The combos' rows in the game language, as form `c`'s method `ᜄ` trims its cached tables.
struct QuestFilterOptions: Sendable {
    var levels: [FilterGroup.Option]
    var types: [FilterGroup.Option]
    var locations: [FilterGroup.Option]
    var monsters: [FilterGroup.Option]

    static func load(in database: Database, language: GameLanguage) async throws(DatabaseError) -> QuestFilterOptions {
        func options(_ sql: String, icon: ((Int) -> String)? = nil) async throws(DatabaseError) -> [FilterGroup.Option] {
            try await database.rows(sql).map { row throws(DatabaseError) in
                let id = try row.int("ID")
                return FilterGroup.Option(value: id, title: try row.string("Name"), iconName: icon?(id))
            }
        }
        // `ID_Mon_Name` without its "---" row and 1–36, with "Minions" second; "Deliver" (0)
        // stays first and "Unstable" (130) last.
        var monsters = try await options(
            "SELECT Mon_ID AS ID, \(language.column("Mon_Name_")) AS Name FROM ID_Mon_Name WHERE Mon_ID = 0 OR Mon_ID > \(QuestFilters.lastSmallMonsterID) ORDER BY Mon_ID",
            icon: { String(format: "Mon_S_%03d", $0) }
        )
        monsters.insert(FilterGroup.Option(value: QuestFilters.minions, title: String(localized: "Minions", table: "Dex")), at: min(1, monsters.count))
        return QuestFilterOptions(
            // `ID_Qst_Lv` without "---" and the 33 single levels after the 12 groups.
            levels: try await options("SELECT Qst_Lv_ID AS ID, \(language.column("Qst_Lv_")) AS Name FROM ID_Qst_Lv WHERE Qst_Lv_ID BETWEEN 1 AND 12 ORDER BY Qst_Lv_ID"),
            types: try await options(
                "SELECT Qst_Type_ID AS ID, \(language.column("Qst_Type_")) AS Name FROM ID_Qst_Type WHERE Qst_Type_ID > 0 ORDER BY Qst_Type_ID",
                icon: { "Qst_Type_\($0)" }
            ),
            // `ID_Loc_Name` without "---" and the 8 day and night variants.
            locations: try await options("SELECT Loc_ID AS ID, \(language.column("Loc_Name_")) AS Name FROM ID_Loc_Name WHERE Loc_ID BETWEEN 1 AND 27 ORDER BY Loc_ID"),
            monsters: monsters
        )
    }
}
