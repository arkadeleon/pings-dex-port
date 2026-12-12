//
//  BowgunAmmoFilters.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/21.
//

import DexAppKit
import Foundation

/// Form `k`'s 152 filter checkboxes, with the meaning of the WHERE clauses its method `ᜁ`
/// builds. Its 41 Show boxes only show columns, so they live in the table instead.
@MainActor
final class BowgunAmmoFilters {
    /// The light and heavy bowgun boxes: an unchecked one adds `AND Wpn_Type_ID <> n`.
    let type = FilterGroup(
        title: String(localized: "Weapon", table: "Dex"),
        kind: .checkboxes,
        options: [WeaponType.lightBowgun, .heavyBowgun].map { FilterGroup.Option(value: $0.rawValue, title: $0.title, iconName: $0.iconName) },
        sortsByName: false
    )
    /// One group per ammo, in `Ammo.all`'s order: a checked Load box for level n adds
    /// `AND Axx_n_Qty > 0` (value n), and a checked Special Fire box `AND Axx_n_SpQty > 0`
    /// (value n + 3), so a bowgun must have everything checked.
    let ammo: [FilterGroup] = Ammo.all.map { ammo in
        FilterGroup(
            title: ammo.name,
            kind: .allOf,
            options: ammo.levels.map { FilterGroup.Option(value: $0, title: String(localized: "Load", table: "Dex") + " " + ammo.title(level: $0)) }
                + ammo.levels.map { FilterGroup.Option(value: $0 + 3, title: String(localized: "SpecialFire", table: "Dex") + " " + ammo.title(level: $0)) },
            sortsByName: false
        )
    }

    var groups: [FilterGroup] {
        [type] + ammo
    }

    func matches(_ bowgun: BowgunAmmo) -> Bool {
        type.matches(bowgun.type) && zip(Ammo.all, ammo).allSatisfy { ammo, group in
            group.selection.isEmpty || group.matchesAll(bowgun.capabilities(of: ammo))
        }
    }
}
