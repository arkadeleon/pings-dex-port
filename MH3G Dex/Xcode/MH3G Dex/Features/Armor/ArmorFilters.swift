//
//  ArmorFilters.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation
import MHDexKit

/// The armor list's filters: part, class and gender icon checkboxes, rarity and slots, and two
/// skill tree pickers.
@MainActor
final class ArmorFilters {
    /// Part checkboxes (`DB_Amr.Part` 1–5).
    let part = FilterGroup(
        title: String(localized: "Part", table: "Dex"),
        kind: .checkboxes,
        options: ArmorPart.allCases.map { FilterGroup.Option(value: $0.rawValue, title: $0.title, iconName: $0.iconName, isTitleHidden: true) },
        sortsByName: false
    )
    /// Blademaster and gunner checkboxes. A piece for both (`BorG` 0) shows while either is on;
    /// with both off, nothing shows.
    let wearerClass = FilterGroup(
        title: String(localized: "BorG", table: "Dex"),
        kind: .checkboxes,
        options: [1, 2].map {
            FilterGroup.Option(value: $0, title: ArmorWearer.classTitle($0) ?? "", iconName: ArmorWearer.classIconName($0), isTitleHidden: true)
        },
        sortsByName: false
    )
    /// Male and female checkboxes, matching `wearerClass` behavior.
    let gender = FilterGroup(
        title: String(localized: "Gender", table: "Dex"),
        kind: .checkboxes,
        options: [1, 2].map {
            FilterGroup.Option(value: $0, title: ArmorWearer.genderTitle($0) ?? "", iconName: ArmorWearer.genderIconName($0), isTitleHidden: true)
        },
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
    /// Skill tree pickers A and B: a piece must have points (positive or negative) in every
    /// selected skill tree.
    let skillTreeA = FilterGroup(title: String(localized: "SkillTreeA", table: "Dex"), kind: .popUp, options: [], sortsByName: true)
    let skillTreeB = FilterGroup(title: String(localized: "SkillTreeB", table: "Dex"), kind: .popUp, options: [], sortsByName: true)

    var groups: [FilterGroup] {
        [part, wearerClass, gender, rarity, slots, skillTreeA, skillTreeB]
    }

    func matches(_ armor: Armor) -> Bool {
        part.matches(armor.part.rawValue)
            && matchesWearer(armor.classRestriction, in: wearerClass)
            && matchesWearer(armor.genderRestriction, in: gender)
            && rarity.matches(armor.rarity)
            && slots.matches(armor.slots)
            && skillTreeA.selection.union(skillTreeB.selection).isSubset(of: armor.skillTreeIDs)
    }

    func setSkillTrees(_ options: [FilterGroup.Option]) {
        skillTreeA.options = options
        skillTreeB.options = options
    }

    /// `0` means "either", which passes while at least one checkbox is enabled.
    private func matchesWearer(_ value: Int, in group: FilterGroup) -> Bool {
        value == 0 ? !group.selection.isEmpty : group.matches(value)
    }
}
