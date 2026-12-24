//
//  ArmorFilters.swift
//  MHX Dex
//
//  Created by Leon Li on 2026/12/24.
//

import DexAppKit
import Foundation
import MHDexKit

/// The armor list's filter: part, class, gender, rarity, slots, and skill tree combos A and B.
@MainActor
final class ArmorFilters {
    let part = FilterGroup(
        title: String(localized: "Part", table: "Dex"),
        kind: .checkboxes,
        options: ArmorPart.allCases.map { FilterGroup.Option(value: $0.rawValue, title: $0.title, iconName: $0.iconName, isTitleHidden: true) },
        sortsByName: false
    )
    let wearerClass = FilterGroup(
        title: String(localized: "BorG", table: "Dex"),
        kind: .checkboxes,
        options: [1, 2].map { FilterGroup.Option(value: $0, title: ArmorWearer.classTitle($0) ?? "", iconName: ArmorWearer.classIconName($0), isTitleHidden: true) },
        sortsByName: false
    )
    let gender = FilterGroup(
        title: String(localized: "Gender", table: "Dex"),
        kind: .checkboxes,
        options: [1, 2].map { FilterGroup.Option(value: $0, title: ArmorWearer.genderTitle($0) ?? "", iconName: ArmorWearer.genderIconName($0), isTitleHidden: true) },
        sortsByName: false
    )
    let rarity = FilterGroup(
        title: String(localized: "Rare", table: "Dex"),
        kind: .checkboxes,
        options: Armor.rarities.map { FilterGroup.Option(value: $0, title: String($0)) },
        sortsByName: false
    )
    let slots = FilterGroup(
        title: String(localized: "Slot", table: "Dex"),
        kind: .checkboxes,
        options: (0...3).map { FilterGroup.Option(value: $0, title: String($0)) },
        sortsByName: false
    )
    let skillTreeA = FilterGroup(title: String(localized: "SkillTreeA", table: "Dex"), kind: .popUp, options: [], sortsByName: true)
    let skillTreeB = FilterGroup(title: String(localized: "SkillTreeB", table: "Dex"), kind: .popUp, options: [], sortsByName: true)

    var groups: [FilterGroup] {
        [part, wearerClass, gender, rarity, slots, skillTreeA, skillTreeB]
    }

    func matches(_ armor: Armor) -> Bool {
        part.matches(armor.part.rawValue)
            && matchesWearer(armor.classRestriction, wearerClass)
            && matchesWearer(armor.genderRestriction, gender)
            && rarity.matches(armor.rarity)
            && slots.matches(armor.slots)
            && skillTreeA.selection.union(skillTreeB.selection).isSubset(of: armor.skillTreeIDs)
    }

    private func matchesWearer(_ value: Int, _ group: FilterGroup) -> Bool {
        value == 0 ? !group.selection.isEmpty : group.matches(value)
    }

    func setSkillTrees(_ options: [FilterGroup.Option]) {
        skillTreeA.options = options
        skillTreeB.options = options
    }
}

enum ArmorFilterQueries {
    static func skillTreeOptions(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [FilterGroup.Option] {
        try await database.rows("SELECT SklTree_ID, \(language.column("SklTree_Name_")) AS Name FROM ID_SklTree_Name WHERE SklTree_ID > 0 ORDER BY SklTree_ID").map { row throws(DatabaseError) in
            FilterGroup.Option(value: try row.int("SklTree_ID"), title: try row.string("Name"))
        }
    }
}
