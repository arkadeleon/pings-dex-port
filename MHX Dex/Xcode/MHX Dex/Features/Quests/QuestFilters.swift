//
//  QuestFilters.swift
//  MHX Dex
//
//  Created by Leon Li on 2026/12/24.
//

import DexAppKit
import Foundation

/// The quest list's filter: 7 board icon checkboxes, Talk, Key, and Level/Type/Location/Monster pop-ups.
@MainActor
final class QuestFilters {
    nonisolated static let minions = -1
    /// Remobra (34) is the last small monster in MHX; Seltas (35) is the first large monster.
    nonisolated static let lastSmallMonsterID = 34
    /// Locations 1–21 are the listed locations; 22–29 are day/night variants of 1–4.
    nonisolated static let lastListedLocationID = 21

    /// `ID_Qst_Lv` groups 1–9 → the `Qst_Lv_ID` ranges they cover in MHX.
    nonisolated static let levelRanges: [Int : ClosedRange<Int>] = [
        1 : 10...15, 2 : 10...15,
        3 : 16...23, 4 : 16...18, 5 : 19...22, 6 : 23...23,
        7 : 24...30, 8 : 24...26, 9 : 27...30,
    ]

    /// Locations 1–4 → their day and night variants (22–29).
    nonisolated static let locationRanges: [Int : ClosedRange<Int>] = [
        1 : 22...23, 2 : 24...25, 3 : 26...27, 4 : 28...29,
    ]

    let board = FilterGroup(
        title: String(localized: "Quest Board"),
        kind: .checkboxes,
        options: (1...7).map { FilterGroup.Option(value: $0, title: String(localized: "Quest Board \($0)"), iconName: "QstIcon_\($0)", isTitleHidden: true) },
        sortsByName: false
    )
    let talk = FilterGroup(
        title: String(localized: "Starts from a Conversation"),
        kind: .toggle,
        options: [FilterGroup.Option(value: 1, title: String(localized: "Starts from a Conversation"), iconName: "QstIcon_8")],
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
        [board, talk, key, level, type, location, monster]
    }

    func matches(_ quest: Quest) -> Bool {
        board.matches(quest.boardIcon)
            && talk.matches(quest.isTalk ? 1 : 0)
            && key.matches(quest.keyID == 1 || quest.keyID == 2 ? 1 : 0)
            && level.selection.allSatisfy { Self.levelRanges[$0]?.contains(quest.levelID) ?? false }
            && type.matches(quest.typeID)
            && location.selection.allSatisfy { (Self.locationRanges[$0] ?? $0...$0).contains(quest.locationID) }
            && monster.selection.allSatisfy { has(monster: $0, quest) }
    }

    func setOptions(_ options: QuestFilterOptions) {
        level.options = options.levels
        type.options = options.types
        location.options = options.locations
        monster.options = options.monsters
    }

    private func has(monster id: Int, _ quest: Quest) -> Bool {
        if id == Self.minions {
            return quest.monsterIDs.prefix(5).contains { (1...Self.lastSmallMonsterID).contains($0) }
        }
        return quest.monsterIDs.contains(id)
    }
}

struct QuestFilterOptions: Sendable {
    var levels: [FilterGroup.Option]
    var types: [FilterGroup.Option]
    var locations: [FilterGroup.Option]
    var monsters: [FilterGroup.Option]
}

enum QuestFilterQueries {
    static func load(in database: Database, language: GameLanguage) async throws(DatabaseError) -> QuestFilterOptions {
        func options(_ sql: String, icon: ((Int) -> String)? = nil) async throws(DatabaseError) -> [FilterGroup.Option] {
            try await database.rows(sql).map { row throws(DatabaseError) in
                let id = try row.int("ID")
                return FilterGroup.Option(value: id, title: try row.string("Name"), iconName: icon?(id))
            }
        }
        var monsters = try await options(
            "SELECT Mon_ID AS ID, \(language.column("Mon_Name_")) AS Name FROM ID_Mon_Name WHERE Mon_ID = 0 OR Mon_ID > \(QuestFilters.lastSmallMonsterID) ORDER BY Mon_ID",
            icon: { String(format: "Mon_S_%03d", $0) }
        )
        monsters.insert(FilterGroup.Option(value: QuestFilters.minions, title: String(localized: "Minions", table: "Dex")), at: min(1, monsters.count))
        return QuestFilterOptions(
            levels: try await options("SELECT Qst_Lv_ID AS ID, \(language.column("Qst_Lv_")) AS Name FROM ID_Qst_Lv WHERE Qst_Lv_ID BETWEEN 1 AND 9 ORDER BY Qst_Lv_ID"),
            types: try await options(
                "SELECT Qst_Type_ID AS ID, \(language.column("Qst_Type_")) AS Name FROM ID_Qst_Type WHERE Qst_Type_ID > 0 ORDER BY Qst_Type_ID",
                icon: { "Qst_Type_\($0)" }
            ),
            locations: try await options("SELECT Loc_ID AS ID, \(language.column("Loc_Name_")) AS Name FROM ID_Loc_Name WHERE Loc_ID BETWEEN 1 AND \(QuestFilters.lastListedLocationID) ORDER BY Loc_ID"),
            monsters: monsters
        )
    }
}
