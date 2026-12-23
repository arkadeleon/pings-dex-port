//
//  Weapon.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation

/// The 12 weapon classes in MH3G, numbered like `DB_Wpn.Wpn_Type_ID`.
enum WeaponType: Int, CaseIterable, Sendable {
    case greatSword = 1
    case longSword
    case swordAndShield
    case dualBlades
    case hammer
    case huntingHorn
    case lance
    case gunlance
    case switchAxe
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
        case .lightBowgun: String(localized: "Light Bowgun")
        case .heavyBowgun: String(localized: "Heavy Bowgun")
        case .bow: String(localized: "Bow")
        }
    }

    var iconName: String {
        String(format: "Wpn_%02d01", rawValue)
    }
}

/// A weapon's list row from `DB_Wpn`, with its name in the game data language.
struct Weapon: RowDecodable, Hashable, Sendable {
    struct SpecialAttack: Hashable, Sendable {
        let id: Int
        let name: String
        /// Negative values denote an Awaken (FreeElement) hidden element or status.
        let points: Int

        var formattedText: String {
            points < 0 ? "\(name) (\(-points))" : "\(name) \(points)"
        }
    }

    let id: Int
    let type: WeaponType
    let name: String
    let rarity: Int
    let attack: Int
    let specialAttacks: [SpecialAttack]
    let affinity: Double
    let defense: Int
    let slots: Int
    let upgradeCount: Int
    let producePrice: Int
    let upgradePrice: Int

    static let rarities = 1...10

    var iconName: String {
        String(format: "Wpn_%02d%02d", type.rawValue, rarity)
    }

    var specialAttackText: String {
        specialAttacks.map(\.formattedText).joined(separator: "; ")
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Wpn_ID")
        let typeID = try row.int("Wpn_Type_ID")
        guard let type = WeaponType(rawValue: typeID) else {
            throw DatabaseError.typeMismatch(column: "Wpn_Type_ID", expected: "a weapon class, 1–12", actual: SQLValue(typeID))
        }
        self.type = type
        name = try row.string("Wpn_Name")
        rarity = try row.int("Rare")
        attack = try row.int("Atk")
        var specialAttacks: [SpecialAttack] = []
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
}

/// The upgrade tree decoded directly from `DB_Wpn`'s pre-order `Child` counts.
struct WeaponTree: Sendable {
    let upgrades: [Int : [Int]]
    let parents: [Int : Int]

    func children(of id: Int) -> [Int] {
        upgrades[id] ?? []
    }

    func parent(of id: Int) -> Int? {
        parents[id]
    }
}

enum WeaponQueries {
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Weapon] {
        try await database.fetch(Weapon.self, select(language) + " ORDER BY A.Wpn_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Weapon? {
        try await database.fetchFirst(Weapon.self, select(language) + " WHERE A.Wpn_ID = ?", [SQLValue(id)])
    }

    static func find(_ ids: [Int], in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Weapon] {
        var weapons: [Weapon] = []
        for id in ids {
            if let weapon = try await find(id, in: database, language: language) {
                weapons.append(weapon)
            }
        }
        return weapons
    }

    /// Reconstructs the weapon upgrade tree for all 12 classes from `DB_Wpn.Child` pre-order counts.
    static func tree(in database: Database) async throws(DatabaseError) -> WeaponTree {
        var upgrades: [Int : [Int]] = [:]
        var parents: [Int : Int] = [:]
        var currentType: Int?
        var stack: [(id: Int, remaining: Int)] = []

        for row in try await database.rows("SELECT Wpn_ID, Wpn_Type_ID, Child FROM DB_Wpn ORDER BY Wpn_Type_ID, Wpn_ID") {
            let id = try row.int("Wpn_ID")
            let typeID = try row.int("Wpn_Type_ID")
            let childCount = try row.int("Child")
            if currentType != typeID {
                currentType = typeID
                stack.removeAll()
            }
            if !stack.isEmpty {
                let parentID = stack[stack.count - 1].id
                upgrades[parentID, default: []].append(id)
                parents[id] = parentID
                stack[stack.count - 1].remaining -= 1
                if stack[stack.count - 1].remaining == 0 {
                    stack.removeLast()
                }
            }
            if childCount > 0 {
                stack.append((id, childCount))
            }
        }
        return WeaponTree(upgrades: upgrades, parents: parents)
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
