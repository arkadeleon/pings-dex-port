//
//  Weapon.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation
import MHDexKit

/// The 14 weapon classes, numbered like `DB_Wpn.Wpn_Type_ID`.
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

    /// The class picker's 16 px icon, a rarity-1 weapon of the class.
    var iconName: String {
        String(format: "Wpn_%02d01", rawValue)
    }

    /// Prefix of the weapon's picture in `EquipmentImages.xcassets/WpnImg`.
    var picturePrefix: String {
        switch self {
        case .greatSword: "G_Swd"
        case .longSword: "L_Swd"
        case .swordAndShield: "S_Swd"
        case .dualBlades: "D_Bld"
        case .hammer: "Ham"
        case .huntingHorn: "Hrn"
        case .lance: "Lan"
        case .gunlance: "G_Lan"
        case .switchAxe: "S_Axe"
        case .chargeBlade: "C_Axe"
        case .insectGlaive: "I_Gla"
        case .lightBowgun: "L_Bg"
        case .heavyBowgun: "H_Bg"
        case .bow: "Bow"
        }
    }

    var isMelee: Bool {
        rawValue <= WeaponType.insectGlaive.rawValue
    }

    var isBowgun: Bool {
        self == .lightBowgun || self == .heavyBowgun
    }
}

/// A weapon's core row from `DB_Wpn`, with its name in the game data language.
struct Weapon: RowDecodable, Hashable {
    /// An element or status (`ID_Wpn_SpAtk` 1–9, icon `Stat_nn`). Dual blades can have two.
    struct SpecialAttack: Hashable, Sendable {
        let id: Int
        let name: String
        let points: Int
    }

    let id: Int
    let type: WeaponType
    let name: String
    let tex: Int
    let rarity: Int
    let attack: Int
    let specialAttacks: [SpecialAttack]
    /// −0.3…1.0.
    let affinity: Double
    let defense: Int
    let slotLevels: SlotLevels
    /// How many weapons it upgrades into (`Child`); 0 means fully upgraded.
    let upgradeCount: Int
    let producePrice: Int
    let upgradePrice: Int

    /// `Wpn_<class><rarity>`.
    var iconName: String {
        String(format: "Wpn_%02d%02d", type.rawValue, rarity)
    }

    /// Weapon picture in `EquipmentImages.xcassets/WpnImg`.
    var pictureName: String {
        String(format: "%@_%03d", type.picturePrefix, tex)
    }

    /// Element/status summary, such as `"Fire 25"` or `"Fire 25; Poison 18"`.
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
        tex = try row.int("Tex")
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
        slotLevels = SlotLevels(
            try row.int("Slot1"),
            try row.int("Slot2"),
            try row.int("Slot3"),
            rampage: try row.int("SlotR")
        )
        upgradeCount = try row.int("Child")
        producePrice = try row.int("ProPx")
        upgradePrice = try row.int("LvUpPx")
    }
}

/// Queries for core `Weapon` rows.
enum WeaponQuery {
    static let rarities = 1...10

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Weapon] {
        try await database.fetch(Weapon.self, select(language) + " WHERE A.Valid = 1 ORDER BY A.Wpn_ID")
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

    private static func select(_ language: GameLanguage) -> String {
        let spAtk = language.column("Wpn_SpAtk_")
        return """
            SELECT A.Wpn_ID, A.Wpn_Type_ID, B.\(language.column("Wpn_Name_")) AS Wpn_Name, A.Tex, A.Child, A.Rare, A.Atk,
                   A.SpAtk1_ID, A.SpAtk1_Pt, C.\(spAtk) AS SpAtk1_Name, A.SpAtk2_ID, A.SpAtk2_Pt, D.\(spAtk) AS SpAtk2_Name,
                   A.Affinity, A.Def, A.Slot1, A.Slot2, A.Slot3, A.SlotR, A.ProPx, A.LvUpPx
            FROM DB_Wpn AS A
            JOIN ID_Wpn_Name AS B ON A.Wpn_ID = B.Wpn_ID
            JOIN ID_Wpn_SpAtk AS C ON A.SpAtk1_ID = C.Wpn_SpAtk_ID
            JOIN ID_Wpn_SpAtk AS D ON A.SpAtk2_ID = D.Wpn_SpAtk_ID
            """
    }
}

/// The upgrade tree extracted from `MHRS Dex.exe` into `WeaponTree.json`
/// (`{"<Wpn_ID>": [<upgrade Wpn_ID>, …]}`), deduplicating the 3 duplicate links in the original tree.
enum WeaponTree {
    /// Upgrades by weapon ID.
    static let upgrades: [Int : [Int]] = {
        guard let url = Bundle.main.url(forResource: "WeaponTree", withExtension: "json") else { return [:] }
        return (try? decode(Data(contentsOf: url))) ?? [:]
    }()

    /// The weapon that upgrades into `id`, if any.
    static func parent(of id: Int) -> Int? {
        parents[id]
    }

    private static let parents: [Int : Int] = {
        var parents: [Int : Int] = [:]
        for (parent, children) in upgrades {
            for child in children where parents[child] == nil {
                parents[child] = parent
            }
        }
        return parents
    }()

    static func decode(_ data: Data) throws -> [Int : [Int]] {
        let json = try JSONDecoder().decode([String : [Int]].self, from: data)
        var result: [Int : [Int]] = [:]
        result.reserveCapacity(json.count)
        for (key, value) in json {
            guard let id = Int(key) else { continue }
            var seen: Set<Int> = []
            result[id] = value.filter { seen.insert($0).inserted }
        }
        return result
    }
}
