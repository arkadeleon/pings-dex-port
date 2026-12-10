//
//  Weapon.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import DexAppKit
import Foundation

/// The 14 weapon classes, numbered like `DB_Wpn.Wpn_Type_ID`.
///
/// The game data doesn't name them (form `t` picks a class with 14 icon radios), so the names
/// are the app's own strings.
nonisolated enum WeaponType: Int, CaseIterable, Sendable {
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

    var title: String {
        switch self {
        case .greatSword: String(localized: "Great Sword")
        case .longSword: String(localized: "Long Sword")
        case .swordAndShield: String(localized: "Sword & Shield")
        case .dualBlades: String(localized: "Dual Blades")
        case .hammer: String(localized: "Hammer")
        case .huntingHorn: String(localized: "Hunting Horn")
        case .lance: String(localized: "Lance")
        case .gunlance: String(localized: "Gunlance")
        case .switchAxe: String(localized: "Switch Axe")
        case .chargeBlade: String(localized: "Charge Blade")
        case .insectGlaive: String(localized: "Insect Glaive")
        case .lightBowgun: String(localized: "Light Bowgun")
        case .heavyBowgun: String(localized: "Heavy Bowgun")
        case .bow: String(localized: "Bow")
        }
    }

    /// The radio button's 16 px icon, a rarity-1 weapon of the class.
    var iconName: String {
        String(format: "Wpn_%02d01", rawValue)
    }
}

/// A weapon's list row from `DB_Wpn`, with its name in the game data language.
nonisolated struct Weapon: RowDecodable, Hashable {
    /// An element or status (`ID_Wpn_SpAtk` 1–9, icon `Stat_nn`). Dual blades can have two.
    struct SpecialAttack: Hashable, Sendable {
        let id: Int
        let name: String
        let points: Int
    }

    let id: Int
    let type: WeaponType
    let name: String
    let rarity: Int
    let attack: Int
    let specialAttacks: [SpecialAttack]
    /// −0.7…0.65.
    let affinity: Double
    let defense: Int
    let slots: Int
    /// How many weapons it upgrades into (`Child`); 0 means fully upgraded.
    let upgradeCount: Int
    let producePrice: Int
    let upgradePrice: Int

    /// The rarities weapons have.
    static let rarities = 1...11

    /// `Wpn_<class><rarity>`, as form `t` picks it from `Rare`.
    var iconName: String {
        String(format: "Wpn_%02d%02d", type.rawValue, rarity)
    }

    /// Form `t`'s Sp.Atk column, filled by the data layer: "Fire 250", and "; Water 180" for
    /// a second one.
    var specialAttackText: String {
        specialAttacks.map { "\($0.name) \($0.points)" }.joined(separator: "; ")
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Wpn_ID")
        let typeID = try row.int("Wpn_Type_ID")
        guard let type = WeaponType(rawValue: typeID) else {
            throw DatabaseError.typeMismatch(column: "Wpn_Type_ID", expected: "a weapon class, 1–14", actual: SQLValue(typeID))
        }
        self.type = type
        name = try row.string("Wpn_Name")
        rarity = try row.int("Rare")
        attack = try row.int("Atk")
        var specialAttacks: [SpecialAttack] = []
        // −1 is none; the exe skips it whatever the points say.
        for n in 1...2 {
            let id = try row.int("SpAtk\(n)_ID")
            if id != -1 {
                specialAttacks.append(SpecialAttack(id: id, name: try row.string("SpAtk\(n)_Name"), points: try row.int("SpAtk\(n)_Pt")))
            }
        }
        self.specialAttacks = specialAttacks
        affinity = try row.double("Affinity")
        defense = try row.int("Def")
        slots = try row.int("Slot")
        upgradeCount = try row.int("Child")
        producePrice = try row.int("ProPx")
        upgradePrice = try row.int("LvUpPx")
    }

    /// Every weapon of every class, in ID order, as form `t`'s list query loads one class.
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Weapon] {
        try await database.fetch(Weapon.self, select(language) + " ORDER BY A.Wpn_ID")
    }

    /// The weapon with ID `id`.
    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Weapon? {
        try await database.fetchFirst(Weapon.self, select(language) + " WHERE A.Wpn_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        let spAtk = language.column("Wpn_SpAtk_")
        return """
            SELECT A.Wpn_ID, Wpn_Type_ID, B.\(language.column("Wpn_Name_")) AS Wpn_Name, Child, Rare, Atk,
                   SpAtk1_ID, SpAtk1_Pt, C.\(spAtk) AS SpAtk1_Name, SpAtk2_ID, SpAtk2_Pt, D.\(spAtk) AS SpAtk2_Name,
                   Affinity, Def, Slot, ProPx, LvUpPx
            FROM DB_Wpn AS A
            JOIN ID_Wpn_Name AS B ON A.Wpn_ID = B.Wpn_ID
            JOIN ID_Wpn_SpAtk AS C ON A.SpAtk1_ID = C.Wpn_SpAtk_ID
            JOIN ID_Wpn_SpAtk AS D ON A.SpAtk2_ID = D.Wpn_SpAtk_ID
            """
    }
}

/// The upgrade tree, which form `t` hard-codes as `TreeNode`s indexed by `Wpn_ID`.
/// `Tools/extract_weapon_tree.py` extracted it into `WeaponTree.json`
/// (`{"<Wpn_ID>": [<upgrade Wpn_ID>, …]}`), children in the exe's order.
///
/// The exe adds each class's roots in `Wpn_ID` order (traced in Phase 8), so the roots are
/// simply the weapons nothing upgrades into.
nonisolated enum WeaponTree {
    /// Upgrades by weapon ID.
    static let upgrades: [Int: [Int]] = {
        guard let url = Bundle.main.url(forResource: "WeaponTree", withExtension: "json") else { return [:] }
        return (try? decode(Data(contentsOf: url))) ?? [:]
    }()

    static func decode(_ data: Data) throws -> [Int: [Int]] {
        let json = try JSONDecoder().decode([String: [Int]].self, from: data)
        return Dictionary(uniqueKeysWithValues: json.compactMap { key, value in Int(key).map { ($0, value) } })
    }
}
