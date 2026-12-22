//
//  ArmorFilters.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation
import MHDexKit

/// The armor list's filter: Part, Rank, Gender, Rarity, Slot level, and two Skill selectors.
@MainActor
final class ArmorFilters {
    let part = FilterGroup(
        title: String(localized: "Part", table: "Dex"),
        kind: .checkboxes,
        options: ArmorPart.allCases.map { FilterGroup.Option(value: $0.rawValue, title: $0.title, iconName: $0.iconName, isTitleHidden: true) },
        sortsByName: false
    )
    let rank = FilterGroup(
        title: String(localized: "Rank", table: "Dex"),
        kind: .checkboxes,
        options: [
            FilterGroup.Option(value: 1, title: String(localized: "LowRank", table: "Dex"), iconName: "Rank_1"),
            FilterGroup.Option(value: 2, title: String(localized: "HighRank", table: "Dex"), iconName: "Rank_2"),
            FilterGroup.Option(value: 3, title: String(localized: "Master"), iconName: "Rank_3"),
        ],
        sortsByName: false
    )
    let gender = FilterGroup(
        title: String(localized: "Gender", table: "Dex"),
        kind: .checkboxes,
        options: [1, 2].map { FilterGroup.Option(value: $0, title: ArmorGender.title($0) ?? "", iconName: ArmorGender.iconName($0), isTitleHidden: true) },
        sortsByName: false
    )
    let rarity = FilterGroup(
        title: String(localized: "Rare", table: "Dex"),
        kind: .checkboxes,
        options: ArmorQuery.rarities.map { FilterGroup.Option(value: $0, title: String($0)) },
        sortsByName: false
    )
    let slots = FilterGroup(
        title: String(localized: "Slot", table: "Dex"),
        kind: .checkboxes,
        options: [FilterGroup.Option(value: 0, title: String(localized: "None"))]
            + (1...4).map { FilterGroup.Option(value: $0, title: "Lv\($0)") },
        sortsByName: false
    )
    let skillA = FilterGroup(title: String(localized: "SkillTreeA", table: "Dex"), kind: .popUp, options: [], sortsByName: true)
    let skillB = FilterGroup(title: String(localized: "SkillTreeB", table: "Dex"), kind: .popUp, options: [], sortsByName: true)

    var groups: [FilterGroup] {
        [part, rank, gender, rarity, slots, skillA, skillB]
    }

    func matches(_ armor: Armor) -> Bool {
        let standardLevels = armor.slotLevels.slots.filter { $0 > 0 }
        let slotValues = standardLevels.isEmpty ? [0] : standardLevels
        let genderMatches = armor.genderRestriction == 3 ? !gender.selection.isEmpty : gender.matches(armor.genderRestriction)

        return part.matches(armor.part.rawValue)
            && rank.matches(armor.rankID)
            && genderMatches
            && rarity.matches(armor.rarity)
            && slotValues.contains(where: slots.matches)
            && skillA.selection.union(skillB.selection).isSubset(of: armor.skillTreeIDs)
    }

    func setOptions(ranks: [FilterGroup.Option], skills: [FilterGroup.Option]) {
        rank.options = ranks
        skillA.options = skills
        skillB.options = skills
    }
}

/// Queries for localized armor filter option lists.
enum ArmorFilterQuery {
    static func rankOptions(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [FilterGroup.Option] {
        try await database.rows("SELECT Rank_ID, \(language.column("Rank_")) AS Name FROM ID_Rank WHERE Rank_ID > 0 ORDER BY Rank_ID").map { row throws(DatabaseError) in
            let id = try row.int("Rank_ID")
            return FilterGroup.Option(value: id, title: try row.string("Name"), iconName: "Rank_\(id)")
        }
    }

    static func skillOptions(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [FilterGroup.Option] {
        try await database.rows("""
            SELECT T.SklTree_ID, T.Color, N.\(language.column("SklTree_Name_")) AS Name
            FROM DB_SklTree AS T
            JOIN ID_SklTree_Name AS N ON T.SklTree_ID = N.SklTree_ID
            ORDER BY T.SklTree_ID
            """).map { row throws(DatabaseError) in
            let icon = String(format: "SklTree_%02d", try row.int("Color"))
            return FilterGroup.Option(value: try row.int("SklTree_ID"), title: try row.string("Name"), iconName: icon)
        }
    }
}
