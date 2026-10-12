//
//  Weapon.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import Foundation

/// The 14 weapon classes, numbered like `DB_Wpn.Wpn_Type_ID`.
///
/// The game data has no names for them (the Windows app picks a class with icon buttons),
/// so the names are this app's own strings.
nonisolated enum WeaponType: Int, CaseIterable, Identifiable, Hashable, Sendable {
    case greatSword = 1
    case longSword
    case swordAndShield
    case dualBlades
    case hammer
    case huntingHorn
    case lance
    case gunlance
    case switchAxe
    case chargeBlade
    case insectGlaive
    case lightBowgun
    case heavyBowgun
    case bow

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .greatSword: "Great Sword"
        case .longSword: "Long Sword"
        case .swordAndShield: "Sword & Shield"
        case .dualBlades: "Dual Blades"
        case .hammer: "Hammer"
        case .huntingHorn: "Hunting Horn"
        case .lance: "Lance"
        case .gunlance: "Gunlance"
        case .switchAxe: "Switch Axe"
        case .chargeBlade: "Charge Blade"
        case .insectGlaive: "Insect Glaive"
        case .lightBowgun: "Light Bowgun"
        case .heavyBowgun: "Heavy Bowgun"
        case .bow: "Bow"
        }
    }

    var iconName: String {
        String(format: "Wpn_%02d01", rawValue)
    }
}

/// A weapon's list-row stats from `DB_Wpn`.
nonisolated struct Weapon: RowDecodable, Identifiable, Hashable {
    /// An element or status a weapon deals (`ID_Wpn_SpAtk`, icon `Stat_nn`).
    struct SpecialAttack: Hashable, Sendable {
        let statID: Int
        let value: Int
    }

    let id: Int
    let typeID: Int
    let name: String
    let rarity: Int
    let attack: Int
    /// Up to two: dual blades can carry a second element.
    let specialAttacks: [SpecialAttack]
    /// −1…1.
    let affinity: Double
    let slots: Int
    /// The number of upgrades (`Child`); 0 means fully upgraded.
    let upgradeCount: Int

    var iconName: String {
        String(format: "Wpn_%02d%02d", typeID, rarity)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Wpn_ID")
        typeID = try row.int("Wpn_Type_ID")
        name = try row.string("Wpn_Name")
        rarity = try row.int("Rare")
        attack = try row.int("Atk")
        var specialAttacks: [SpecialAttack] = []
        for n in 1...2 {
            let statID = try row.int("SpAtk\(n)_ID")
            if statID > 0 {
                specialAttacks.append(SpecialAttack(statID: statID, value: try row.int("SpAtk\(n)_Pt")))
            }
        }
        self.specialAttacks = specialAttacks
        affinity = try row.double("Affinity")
        slots = try row.int("Slot")
        upgradeCount = try row.int("Child")
    }

    /// All weapons of one class, in `Wpn_ID` order, as the Windows app's weapon query loads them.
    static func all(of type: WeaponType, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Weapon] {
        try await database.query("""
            SELECT A.Wpn_ID, Wpn_Type_ID, B.\(language.column(prefix: "Wpn_Name_")) AS Wpn_Name, Child, Rare, Atk,
                   SpAtk1_ID, SpAtk1_Pt, SpAtk2_ID, SpAtk2_Pt, Affinity, Slot
            FROM DB_Wpn AS A JOIN ID_Wpn_Name AS B ON A.Wpn_ID = B.Wpn_ID
            WHERE Wpn_Type_ID = ? ORDER BY A.Wpn_ID
            """, [SQLValue(type.rawValue)])
    }

    /// The given weapons, in the order of `ids`.
    static func find(_ ids: [Weapon.ID], in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Weapon] {
        guard !ids.isEmpty else {
            return []
        }
        let placeholders = Array(repeating: "?", count: ids.count).joined(separator: ", ")
        let weapons: [Weapon] = try await database.query("""
            SELECT A.Wpn_ID, Wpn_Type_ID, B.\(language.column(prefix: "Wpn_Name_")) AS Wpn_Name, Child, Rare, Atk,
                   SpAtk1_ID, SpAtk1_Pt, SpAtk2_ID, SpAtk2_Pt, Affinity, Slot
            FROM DB_Wpn AS A JOIN ID_Wpn_Name AS B ON A.Wpn_ID = B.Wpn_ID
            WHERE A.Wpn_ID IN (\(placeholders))
            """, ids.map { SQLValue($0) })
        let byID = Dictionary(uniqueKeysWithValues: weapons.map { ($0.id, $0) })
        return ids.compactMap { byID[$0] }
    }
}

/// A weapon and its upgrades, for `OutlineGroup`.
nonisolated struct WeaponNode: Identifiable, Hashable, Sendable {
    let weapon: Weapon
    /// `nil` for a fully upgraded weapon, so no disclosure arrow is shown.
    let children: [WeaponNode]?

    var id: Weapon.ID { weapon.id }
}

/// The upgrade tree that the Windows app hard-codes in its weapon form, extracted by
/// `Tools/extract_weapon_tree.py` into `WeaponTree.json` (`{"<Wpn_ID>": [<upgrade Wpn_ID>, …]}`).
nonisolated enum WeaponTree {
    /// Upgrades by weapon ID, in the Windows app's order.
    static let upgrades: [Int: [Int]] = {
        guard let url = Bundle.main.url(forResource: "WeaponTree", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let json = try? JSONDecoder().decode([String: [Int]].self, from: data) else {
            return [:]
        }
        return Dictionary(uniqueKeysWithValues: json.compactMap { key, value in
            Int(key).map { ($0, value) }
        })
    }()

    /// Arranges one class's weapons into trees. Roots are weapons no other weapon upgrades into,
    /// in `Wpn_ID` order.
    static func nodes(for weapons: [Weapon], upgrades: [Int: [Int]] = upgrades) -> [WeaponNode] {
        let byID = Dictionary(uniqueKeysWithValues: weapons.map { ($0.id, $0) })
        let upgraded = Set(upgrades.values.joined())

        func node(_ weapon: Weapon) -> WeaponNode {
            let children = (upgrades[weapon.id] ?? []).compactMap { byID[$0] }.map(node)
            return WeaponNode(weapon: weapon, children: children.isEmpty ? nil : children)
        }
        return weapons.filter { !upgraded.contains($0.id) }.map(node)
    }
}
