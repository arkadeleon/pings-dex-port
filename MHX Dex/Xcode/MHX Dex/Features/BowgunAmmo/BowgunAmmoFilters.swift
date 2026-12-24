//
//  BowgunAmmoFilters.swift
//  MHX Dex
//
//  Created by Leon Li on 2026/12/24.
//

import DexAppKit
import Foundation

/// Bowgun Ammo filter: weapon class checkboxes and per-ammo load/special-fire requirements.
@MainActor
final class BowgunAmmoFilters {
    let type = FilterGroup(
        title: String(localized: "Weapon", table: "Dex"),
        kind: .checkboxes,
        options: [WeaponType.lightBowgun, .heavyBowgun].map { FilterGroup.Option(value: $0.rawValue, title: $0.title, iconName: $0.iconName) },
        sortsByName: false
    )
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
