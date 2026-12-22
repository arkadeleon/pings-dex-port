//
//  WeaponFilters.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation
import MHDexKit

/// The weapon list's filter: Sp.Atk, Rarity, Standard Slot level, Rampage Slot level,
/// Fully Upgraded, plus class-specific filters (Horn melody, Gunlance shell type, Phial,
/// Bowgun ammo, Bow arc shot).
@MainActor
final class WeaponFilters {
    let specialAttack = FilterGroup(
        title: String(localized: "SpAtk", table: "Dex"),
        kind: .checkboxes,
        options: WeaponFilterQuery.specialAttackOptions(),
        sortsByName: false
    )
    let rarity = FilterGroup(
        title: String(localized: "Rare", table: "Dex"),
        kind: .checkboxes,
        options: WeaponQuery.rarities.map { FilterGroup.Option(value: $0, title: String($0)) },
        sortsByName: false
    )
    let slots = FilterGroup(
        title: String(localized: "Slot", table: "Dex"),
        kind: .checkboxes,
        options: [FilterGroup.Option(value: 0, title: String(localized: "None"))]
            + (1...4).map { FilterGroup.Option(value: $0, title: "Lv\($0)") },
        sortsByName: false
    )
    let rampageSlot = FilterGroup(
        title: String(localized: "MHRRampageDecoration", table: "Dex"),
        kind: .checkboxes,
        options: [FilterGroup.Option(value: 0, title: String(localized: "None"))]
            + (1...3).map { FilterGroup.Option(value: $0, title: "Lv\($0)") },
        sortsByName: false
    )
    let fullyUpgraded = FilterGroup(
        title: String(localized: "FullyUpgraded", table: "Dex"),
        kind: .toggle,
        options: [FilterGroup.Option(value: 1, title: String(localized: "FullyUpgraded", table: "Dex"))],
        sortsByName: false
    )

    /// Hunting Horn: matches horns that play the chosen melody.
    let melody = FilterGroup(title: String(localized: "HornSong", table: "Dex"), kind: .popUp, options: [], sortsByName: true)
    /// Gunlance: Normal, Wide, or Long (`ID_Wpn_GLShot` 25–27).
    let shellType = FilterGroup(title: String(localized: "ShotType", table: "Dex"), kind: .popUp, options: [], sortsByName: true)
    let switchAxePhial = FilterGroup(title: String(localized: "MHRPhialType", table: "Dex"), kind: .popUp, options: [], sortsByName: true)
    let chargeBladePhial = FilterGroup(title: String(localized: "MHRPhialType", table: "Dex"), kind: .popUp, options: [], sortsByName: true)
    let lightBowgunAmmo = BowgunAmmoFilter(includesRapidFire: true)
    let heavyBowgunAmmo = BowgunAmmoFilter(includesRapidFire: false)
    /// Bow: Recovery, Affinity, or Brace (`ID_Wpn_BowArc` 1–3).
    let arcShot = FilterGroup(title: String(localized: "MHRArcShot", table: "Dex"), kind: .popUp, options: [], sortsByName: true)

    func groups(for type: WeaponType) -> [FilterGroup] {
        [specialAttack, rarity, slots, rampageSlot, fullyUpgraded] + classGroups(for: type)
    }

    func reset() {
        let allGroups = [
            specialAttack, rarity, slots, rampageSlot, fullyUpgraded,
            melody, shellType, switchAxePhial, chargeBladePhial, arcShot,
        ] + lightBowgunAmmo.groups + heavyBowgunAmmo.groups
        for group in allGroups {
            group.reset()
        }
    }

    private func classGroups(for type: WeaponType) -> [FilterGroup] {
        switch type {
        case .huntingHorn: [melody]
        case .gunlance: [shellType]
        case .switchAxe: [switchAxePhial]
        case .chargeBlade: [chargeBladePhial]
        case .lightBowgun: lightBowgunAmmo.groups
        case .heavyBowgun: heavyBowgunAmmo.groups
        case .bow: [arcShot]
        default: []
        }
    }

    func matches(_ detail: WeaponDetail, ammo: WeaponAmmoIndex) -> Bool {
        let weapon = detail.weapon
        let specialAttackIDs = weapon.specialAttacks.isEmpty ? [-1] : weapon.specialAttacks.map(\.id)
        let standardLevels = weapon.slotLevels.slots.filter { $0 > 0 }
        let slotValues = standardLevels.isEmpty ? [0] : standardLevels

        guard specialAttackIDs.contains(where: specialAttack.matches),
              rarity.matches(weapon.rarity),
              slotValues.contains(where: slots.matches),
              rampageSlot.matches(weapon.slotLevels.rampage),
              fullyUpgraded.matches(weapon.upgradeCount == 0 ? 1 : 0) else { return false }

        switch weapon.type {
        case .huntingHorn:
            return melody.selection.isEmpty || detail.melodyIDs.contains(where: melody.matches)
        case .gunlance:
            // GLShot_ID 1–8 Normal (25), 9–16 Wide (26), 17–24 Long (27).
            let kindID = detail.shellTypeID > 0 ? 25 + (detail.shellTypeID - 1) / 8 : -1
            return shellType.matches(kindID)
        case .switchAxe:
            return switchAxePhial.matches(detail.phialID)
        case .chargeBlade:
            return chargeBladePhial.matches(detail.phialID)
        case .lightBowgun:
            return lightBowgunAmmo.matches(ammo[weapon.id] ?? [:])
        case .heavyBowgun:
            return heavyBowgunAmmo.matches(ammo[weapon.id] ?? [:])
        case .bow:
            return arcShot.matches(detail.arcShotID)
        default:
            return true
        }
    }

    func setOptionNames(_ names: WeaponFilterOptionNames) {
        melody.options = names.melodies
        shellType.options = names.shellTypes
        switchAxePhial.options = names.switchAxePhials
        chargeBladePhial.options = names.chargeBladePhials
        lightBowgunAmmo.setOptions(names.ammo)
        heavyBowgunAmmo.setOptions(names.ammo)
        arcShot.options = names.arcShots
    }
}

/// A bowgun class's ammo filter: primary ammo, optional secondary ammo, and (for LBG) Rapid Fire.
@MainActor
final class BowgunAmmoFilter {
    let first = FilterGroup(title: String(localized: "Ammo"), kind: .popUp, options: [], sortsByName: true)
    let second = FilterGroup(title: String(localized: "Second Ammo"), kind: .popUp, options: [], sortsByName: true)
    let rapidFire: FilterGroup?

    var groups: [FilterGroup] {
        [first, second] + (rapidFire.map { [$0] } ?? [])
    }

    init(includesRapidFire: Bool) {
        if includesRapidFire {
            let title = String(localized: "RapidFire", table: "Dex")
            rapidFire = FilterGroup(title: title, kind: .toggle, options: [FilterGroup.Option(value: 1, title: title)], sortsByName: false)
        } else {
            rapidFire = nil
        }
    }

    func setOptions(_ options: [FilterGroup.Option]) {
        first.options = options
        second.options = options
    }

    func matches(_ ammo: [Int : Bool]) -> Bool {
        guard let firstID = first.selection.first else { return true }
        guard let hasRapidFire = ammo[firstID] else { return false }
        if let rapidFire, !rapidFire.selection.isEmpty, !hasRapidFire {
            return false
        }
        guard let secondID = second.selection.first, secondID != firstID else { return true }
        return ammo[secondID] != nil
    }
}

/// Each bowgun's loadable ammo: `weaponID -> [itemID : isRapidFire]`.
typealias WeaponAmmoIndex = [Int : [Int : Bool]]

/// Class filter option lists in one game data language.
struct WeaponFilterOptionNames: Sendable {
    let melodies: [FilterGroup.Option]
    let shellTypes: [FilterGroup.Option]
    let switchAxePhials: [FilterGroup.Option]
    let chargeBladePhials: [FilterGroup.Option]
    let ammo: [FilterGroup.Option]
    let arcShots: [FilterGroup.Option]
}

/// Queries for weapon filter options and bowgun ammo index.
enum WeaponFilterQuery {
    static func specialAttackOptions() -> [FilterGroup.Option] {
        let names = [
            String(localized: "Fire"), String(localized: "Water"), String(localized: "Thunder"),
            String(localized: "Ice"), String(localized: "Dragon"), String(localized: "Poison"),
            String(localized: "Paralysis"), String(localized: "Sleep"), String(localized: "Blast"),
        ]
        return names.enumerated().map { index, name in
            FilterGroup.Option(value: index + 1, title: name, iconName: String(format: "Stat_%02d", index + 1))
        } + [FilterGroup.Option(value: -1, title: String(localized: "NoSpAtk", table: "Dex"))]
    }

    static func loadOptionNames(in database: Database, language: GameLanguage) async throws(DatabaseError) -> WeaponFilterOptionNames {
        func options(_ sql: String, id: String, name: String) async throws(DatabaseError) -> [FilterGroup.Option] {
            try await database.rows(sql).map { row throws(DatabaseError) in
                FilterGroup.Option(value: try row.int(id), title: try row.string(name))
            }
        }
        let ammoOptions = try await database.rows("""
            SELECT DISTINCT A.Itm_ID, I.Icon, I.Color, B.\(language.column("Itm_Name_")) AS Name
            FROM DB_Wpn_Ammo AS A
            JOIN DB_Wpn AS W ON A.Wpn_ID = W.Wpn_ID
            JOIN DB_Itm AS I ON A.Itm_ID = I.Itm_ID
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE W.Wpn_Type_ID IN (12, 13)
            ORDER BY A.Itm_ID
            """).map { row throws(DatabaseError) in
            let icon = String(format: "Itm_%03d_%02d", try row.int("Icon"), try row.int("Color"))
            return FilterGroup.Option(value: try row.int("Itm_ID"), title: try row.string("Name"), iconName: icon)
        }
        return WeaponFilterOptionNames(
            melodies: try await options(
                "SELECT HHSong_ID, \(language.column("HHSong_Name_")) AS Name FROM ID_Wpn_HHSong_Name WHERE HHSong_ID >= 1 ORDER BY HHSong_ID",
                id: "HHSong_ID", name: "Name"
            ),
            shellTypes: try await options(
                "SELECT Wpn_GLShot_ID, \(language.column("Wpn_GLShot_")) AS Name FROM ID_Wpn_GLShot WHERE Wpn_GLShot_ID BETWEEN 25 AND 27 ORDER BY Wpn_GLShot_ID",
                id: "Wpn_GLShot_ID", name: "Name"
            ),
            switchAxePhials: try await options(
                "SELECT Wpn_AxePhial_ID, \(language.column("Wpn_AxePhial_")) AS Name FROM ID_Wpn_AxePhial WHERE Wpn_AxePhial_ID BETWEEN 1 AND 6 ORDER BY Wpn_AxePhial_ID",
                id: "Wpn_AxePhial_ID", name: "Name"
            ),
            chargeBladePhials: try await options(
                "SELECT Wpn_AxePhial_ID, \(language.column("Wpn_AxePhial_")) AS Name FROM ID_Wpn_AxePhial WHERE Wpn_AxePhial_ID IN (5, 7) ORDER BY Wpn_AxePhial_ID",
                id: "Wpn_AxePhial_ID", name: "Name"
            ),
            ammo: ammoOptions,
            arcShots: try await options(
                "SELECT Wpn_BowArc_ID, \(language.column("Wpn_BowArc_")) AS Name FROM ID_Wpn_BowArc WHERE Wpn_BowArc_ID BETWEEN 1 AND 3 ORDER BY Wpn_BowArc_ID",
                id: "Wpn_BowArc_ID", name: "Name"
            )
        )
    }

    static func loadAmmoIndex(in database: Database) async throws(DatabaseError) -> WeaponAmmoIndex {
        var index: WeaponAmmoIndex = [:]
        for row in try await database.rows("""
            SELECT A.Wpn_ID, A.Itm_ID, MAX(A.BGShot_4) AS RapidFire
            FROM DB_Wpn_Ammo AS A
            JOIN DB_Wpn AS W ON A.Wpn_ID = W.Wpn_ID
            WHERE W.Wpn_Type_ID IN (12, 13) AND A.LoadQty > 0
            GROUP BY A.Wpn_ID, A.Itm_ID
            """) {
            index[try row.int("Wpn_ID"), default: [:]][try row.int("Itm_ID")] = try row.int("RapidFire") == 1
        }
        return index
    }
}
