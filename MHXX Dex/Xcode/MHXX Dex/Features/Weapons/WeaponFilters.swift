//
//  WeaponFilters.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import Foundation

/// The weapon list's filter: form `t`'s Sp.Atk icons (with "No Sp.Atk") and Fully Upgraded,
/// plus rarity and slots, which the exe doesn't have. Its class-specific filters come in
/// Phase 10.
final class WeaponFilters {
    let specialAttack = FilterGroup(
        title: String(localized: "SpAtk", table: "Dex"),
        kind: .checkboxes,
        options: WeaponFilters.specialAttackOptions(),
        sortsByName: false
    )
    let rarity = FilterGroup(
        title: String(localized: "Rare", table: "Dex"),
        kind: .checkboxes,
        options: Weapon.rarities.map { FilterGroup.Option(value: $0, title: String($0)) },
        sortsByName: false
    )
    let slots = FilterGroup(
        title: String(localized: "Slot", table: "Dex"),
        kind: .checkboxes,
        options: (0...3).map { FilterGroup.Option(value: $0, title: String($0)) },
        sortsByName: false
    )
    /// The exe's `" AND Child = 0"` checkbox.
    let fullyUpgraded = FilterGroup(
        title: String(localized: "FullyUpgraded", table: "Dex"),
        kind: .toggle,
        options: [FilterGroup.Option(value: 1, title: String(localized: "FullyUpgraded", table: "Dex"))],
        sortsByName: false
    )

    var groups: [FilterGroup] {
        [specialAttack, rarity, slots, fullyUpgraded]
    }

    /// Whether `weapon` passes every group. As in the exe's `SpAtk1_ID = n OR SpAtk2_ID = n`
    /// clauses, a weapon passes the Sp.Atk group when either of its elements is on, and one with
    /// none needs "No Sp.Atk" (−1) on.
    func matches(_ weapon: Weapon) -> Bool {
        let specialAttackIDs = weapon.specialAttacks.isEmpty ? [-1] : weapon.specialAttacks.map(\.id)
        return specialAttackIDs.contains(where: specialAttack.matches)
            && rarity.matches(weapon.rarity)
            && slots.matches(weapon.slots)
            && fullyUpgraded.matches(weapon.upgradeCount == 0 ? 1 : 0)
    }

    /// Fire through blast (`ID_Wpn_SpAtk` 1–9), then No Sp.Atk. The game data's names are
    /// short ("Wat", "Thun"), so the options use the app's names, with the exe's icons.
    private static func specialAttackOptions() -> [FilterGroup.Option] {
        let names = [
            String(localized: "Fire"), String(localized: "Water"), String(localized: "Thunder"),
            String(localized: "Ice"), String(localized: "Dragon"), String(localized: "Poison"),
            String(localized: "Paralysis"), String(localized: "Sleep"), String(localized: "Blast"),
        ]
        return names.enumerated().map { index, name in
            FilterGroup.Option(value: index + 1, title: name, iconName: String(format: "Stat_%02d", index + 1))
        } + [FilterGroup.Option(value: -1, title: String(localized: "NoSpAtk", table: "Dex"))]
    }
}
