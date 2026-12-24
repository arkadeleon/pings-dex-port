//
//  WeaponFilters.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import DexAppKit
import Foundation

/// The weapon list's filter. Every class has form `t`'s Sp.Atk icons (with "No Sp.Atk") and
/// Fully Upgraded, plus rarity and slots, which the exe doesn't have. Some classes add the
/// exe's own filter: horn notes, gunlance shell type, phial, bowgun ammo or bow arc shot.
///
/// Each class keeps its own class filter, so switching classes and back finds it as it was.
@MainActor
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

    /// Hunting horn: every note that's on must be one of the horn's three.
    let notes = FilterGroup(
        title: String(localized: "Notes"),
        kind: .allOf,
        options: HornNote.ids.map { FilterGroup.Option(value: $0, title: HornNote.name($0), iconName: HornNote.iconName($0), isTitleHidden: true) },
        sortsByName: false
    )
    /// Gunlance: Normal, Wide or Long (`ID_Wpn_ShotType` 36–38), which the exe matches as
    /// shell types 1–5, 6–10 and 11–15.
    let shellType = FilterGroup(title: String(localized: "ShotType", table: "Dex"), kind: .popUp, options: [], sortsByName: true)
    let switchAxePhial = FilterGroup(title: String(localized: "Phial", table: "Dex"), kind: .popUp, options: [], sortsByName: true)
    let chargeBladePhial = FilterGroup(title: String(localized: "Phial", table: "Dex"), kind: .popUp, options: [], sortsByName: true)
    let lightBowgunAmmo = BowgunAmmoFilter(specialFireTitle: String(localized: "RapidFire", table: "Dex"))
    let heavyBowgunAmmo = BowgunAmmoFilter(specialFireTitle: String(localized: "CrouchingFire", table: "Dex"))
    /// Bow: Wide, Focus or Blast (`ID_Wpn_BowShot` 1–3).
    let arcShot = FilterGroup(title: String(localized: "ArcShot", table: "Dex"), kind: .popUp, options: [], sortsByName: true)

    /// The groups that apply to `type`'s list.
    func groups(for type: WeaponType) -> [FilterGroup] {
        [specialAttack, rarity, slots, fullyUpgraded] + classGroups(for: type)
    }

    /// Resets the shared groups and every weapon class's own groups.
    func reset() {
        let allGroups = [
            specialAttack, rarity, slots, fullyUpgraded,
            notes, shellType, switchAxePhial, chargeBladePhial, arcShot,
        ] + lightBowgunAmmo.groups + heavyBowgunAmmo.groups
        for group in allGroups {
            group.reset()
        }
    }

    private func classGroups(for type: WeaponType) -> [FilterGroup] {
        switch type {
        case .huntingHorn: [notes]
        case .gunlance: [shellType]
        case .switchAxe: [switchAxePhial]
        case .chargeBlade: [chargeBladePhial]
        case .lightBowgun: lightBowgunAmmo.groups
        case .heavyBowgun: heavyBowgunAmmo.groups
        case .bow: [arcShot]
        default: []
        }
    }

    /// Whether `weapon` passes every group of its class. As in the exe's
    /// `SpAtk1_ID = n OR SpAtk2_ID = n` clauses, a weapon passes the Sp.Atk group when either of
    /// its elements is on, and one with none needs "No Sp.Atk" (−1) on.
    func matches(_ detail: WeaponDetail, ammo: WeaponAmmoIndex) -> Bool {
        let weapon = detail.weapon
        let specialAttackIDs = weapon.specialAttacks.isEmpty ? [-1] : weapon.specialAttacks.map(\.id)
        guard specialAttackIDs.contains(where: specialAttack.matches),
              rarity.matches(weapon.rarity),
              slots.matches(weapon.slots),
              fullyUpgraded.matches(weapon.upgradeCount == 0 ? 1 : 0) else { return false }
        switch weapon.type {
        case .huntingHorn: return notes.matchesAll(Set(detail.notes))
        // The shell type's 1–5 / 6–10 / 11–15 block, as option 36 / 37 / 38.
        case .gunlance: return shellType.matches(detail.shellTypeID > 0 ? 36 + (detail.shellTypeID - 1) / 5 : -1)
        case .switchAxe: return switchAxePhial.matches(detail.phialID)
        case .chargeBlade: return chargeBladePhial.matches(detail.phialID)
        case .lightBowgun: return lightBowgunAmmo.matches(ammo[weapon.id] ?? [:])
        case .heavyBowgun: return heavyBowgunAmmo.matches(ammo[weapon.id] ?? [:])
        case .bow: return arcShot.matches(detail.arcShotID)
        default: return true
        }
    }

    /// Names the class filters' options in the game data language, keeping what's chosen.
    func setOptionNames(_ names: WeaponFilterOptionNames) {
        shellType.options = names.shellTypes
        switchAxePhial.options = names.phials
        chargeBladePhial.options = names.phials
        lightBowgunAmmo.setOptions(names.ammo)
        heavyBowgunAmmo.setOptions(names.ammo)
        arcShot.options = names.arcShots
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

/// A bowgun class's ammo filter: form `t`'s two ammo combos and its special fire checkbox.
///
/// The exe keeps weapons whose `DB_Wpn_Gun` rows load (`LoadQty > 0`) the first ammo, with
/// special fire (`SpFireQty > 0`) if that box is on, and also the second ammo when one is
/// picked that differs from the first. Without a first ammo, the exe ignores the rest; so does
/// the port.
@MainActor
final class BowgunAmmoFilter {
    let first = FilterGroup(title: String(localized: "Ammo"), kind: .popUp, options: [], sortsByName: true)
    let second = FilterGroup(title: String(localized: "Second Ammo"), kind: .popUp, options: [], sortsByName: true)
    let specialFire: FilterGroup

    init(specialFireTitle: String) {
        specialFire = FilterGroup(title: specialFireTitle, kind: .toggle, options: [FilterGroup.Option(value: 1, title: specialFireTitle)], sortsByName: false)
    }

    var groups: [FilterGroup] {
        [first, second, specialFire]
    }

    func setOptions(_ options: [FilterGroup.Option]) {
        first.options = options
        second.options = options
    }

    /// Whether a bowgun with `ammo` (item ID → whether it has special fire) passes.
    func matches(_ ammo: [Int : Bool]) -> Bool {
        guard let firstID = first.selection.first else { return true }
        guard let hasSpecialFire = ammo[firstID], hasSpecialFire || specialFire.selection.isEmpty else { return false }
        guard let secondID = second.selection.first, secondID != firstID else { return true }
        return ammo[secondID] != nil
    }
}

/// The ammo each bowgun loads: item ID → whether some row loading it has special fire.
/// Built from `DB_Wpn_Gun` rows with `LoadQty > 0`, as the exe's ammo filter reads them.
typealias WeaponAmmoIndex = [Int : [Int: Bool]]

/// The class filters' options, named in one game data language.
struct WeaponFilterOptionNames: Sendable {
    let shellTypes: [FilterGroup.Option]
    let phials: [FilterGroup.Option]
    let ammo: [FilterGroup.Option]
    let arcShots: [FilterGroup.Option]

    /// The exe's combo sources (u1704.sql lines 29–32), in their order.
    static func load(in database: Database, language: GameLanguage) async throws(DatabaseError) -> WeaponFilterOptionNames {
        func options(_ sql: String, id: String, name: String, icon: ((Int) -> String)? = nil) async throws(DatabaseError) -> [FilterGroup.Option] {
            try await database.rows(sql).map { row throws(DatabaseError) in
                let value = try row.int(id)
                return FilterGroup.Option(value: value, title: try row.string(name), iconName: icon?(value))
            }
        }
        return WeaponFilterOptionNames(
            shellTypes: try await options("SELECT Wpn_ShotType_ID, \(language.column("Wpn_ShotType_")) AS Name FROM ID_Wpn_ShotType WHERE Wpn_ShotType_ID BETWEEN 36 AND 38", id: "Wpn_ShotType_ID", name: "Name"),
            phials: try await options("SELECT Wpn_AxePhial_ID, \(language.column("Wpn_AxePhial_")) AS Name FROM ID_Wpn_AxePhial WHERE Wpn_AxePhial_ID > 0", id: "Wpn_AxePhial_ID", name: "Name"),
            ammo: try await options("SELECT Itm_ID, \(language.column("Itm_Name_")) AS Name FROM ID_Itm_Name WHERE Itm_ID BETWEEN 99 AND 130", id: "Itm_ID", name: "Name", icon: { String(format: "Itm_%04d", $0) }),
            arcShots: try await options("SELECT Wpn_BowShot_ID, \(language.column("Wpn_BowShot_")) AS Name FROM ID_Wpn_BowShot WHERE Wpn_BowShot_ID BETWEEN 1 AND 3", id: "Wpn_BowShot_ID", name: "Name")
        )
    }

    /// Every bowgun's loadable ammo.
    static func loadAmmoIndex(in database: Database) async throws(DatabaseError) -> WeaponAmmoIndex {
        var index: WeaponAmmoIndex = [:]
        for row in try await database.rows("SELECT Wpn_ID, Itm_ID, max(SpFireQty > 0) AS SpFire FROM DB_Wpn_Gun WHERE LoadQty > 0 GROUP BY Wpn_ID, Itm_ID") {
            index[try row.int("Wpn_ID"), default: [:]][try row.int("Itm_ID")] = try row.int("SpFire") == 1
        }
        return index
    }
}
