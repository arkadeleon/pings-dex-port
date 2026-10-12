//
//  WeaponDetail.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import Foundation

/// A melee weapon's sharpness gauge.
nonisolated struct Sharpness: Hashable, Sendable {
    /// Lengths of red, orange, yellow, green, blue, white and purple, in game units.
    let segments: [Int]

    /// The longest gauge in the data (Handicraft +2 included).
    static let maximumLength = 90

    var isEmpty: Bool {
        segments.allSatisfy { $0 == 0 }
    }

    init(segments: [Int]) {
        self.segments = segments
    }

    /// Decodes `DB_Wpn.Sharp`: seven two-digit lengths, purple first and red last.
    init?(code: String) {
        let digits = Array(code)
        guard digits.count == 14 else {
            return nil
        }
        var segments: [Int] = []
        for start in stride(from: 12, through: 0, by: -2) {
            guard let value = Int(String(digits[start..<start + 2])) else {
                return nil
            }
            segments.append(value)
        }
        self.segments = segments
    }

    /// The gauge without `units` from its sharp end, as the Windows app derives lower Handicraft levels.
    func trimmed(by units: Int) -> Sharpness {
        var remaining = units
        var segments = segments
        for index in segments.indices.reversed() {
            let removed = min(segments[index], remaining)
            segments[index] -= removed
            remaining -= removed
        }
        return Sharpness(segments: segments)
    }
}

/// The detail-screen stats of a weapon from `DB_Wpn`, beyond the list row's.
nonisolated struct WeaponDetail: RowDecodable, Hashable {
    let weapon: Weapon
    let defense: Int
    let producePrice: Int
    let upgradePrice: Int
    /// Sharpness with Handicraft +2, or without Handicraft if `handicraftExtends` is false.
    let sharpness: Sharpness?
    /// Whether Handicraft lengthens the gauge (`SharpP1`).
    let handicraftExtends: Bool

    init(row: Row) throws(DatabaseError) {
        weapon = try Weapon(row: row)
        defense = try row.int("Def")
        producePrice = try row.int("ProPx")
        upgradePrice = try row.int("LvUpPx")
        let sharpness = Sharpness(code: try row.string("Sharp"))
        self.sharpness = sharpness?.isEmpty == false ? sharpness : nil
        handicraftExtends = try row.int("SharpP1") == 1
    }

    /// The gauge at Handicraft level 0, 1 or 2. The Windows app removes 10 and 5 units for levels 0 and 1.
    func sharpness(handicraft level: Int) -> Sharpness? {
        guard let sharpness else {
            return nil
        }
        guard handicraftExtends else {
            return sharpness
        }
        return sharpness.trimmed(by: (2 - min(max(level, 0), 2)) * 5)
    }

    static func find(_ id: Weapon.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> WeaponDetail? {
        try await database.queryFirst("""
            SELECT A.Wpn_ID, Wpn_Type_ID, B.\(language.column(prefix: "Wpn_Name_")) AS Wpn_Name, Child, Rare, Atk,
                   SpAtk1_ID, SpAtk1_Pt, SpAtk2_ID, SpAtk2_Pt, Affinity, Slot, Def, ProPx, LvUpPx, Sharp, SharpP1
            FROM DB_Wpn AS A JOIN ID_Wpn_Name AS B ON A.Wpn_ID = B.Wpn_ID
            WHERE A.Wpn_ID = ?
            """, [SQLValue(id)])
    }
}

/// One crafting material (`DB_ItmtoWpn`).
nonisolated struct WeaponMaterial: RowDecodable, Identifiable, Hashable {
    /// `DB_ItmtoWpn.Type`: produce (forge from scratch) or upgrade.
    enum Kind: String, Sendable {
        case produce = "P"
        case upgrade = "U"
    }

    let id: Int
    let itemID: Item.ID
    let itemName: String
    let quantity: Int

    var itemIconName: String {
        String(format: "Itm_%04d", itemID)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("ID")
        itemID = try row.int("Itm_ID")
        itemName = try row.string("Itm_Name")
        quantity = try row.int("Qty")
    }

    /// Mirrors the Windows app's produce and upgrade material queries.
    static func all(_ kind: Kind, for weaponID: Weapon.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [WeaponMaterial] {
        try await database.query("""
            SELECT A.ID, A.Itm_ID, B.\(language.column(prefix: "Itm_Name_")) AS Itm_Name, Qty
            FROM DB_ItmtoWpn AS A JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.Wpn_ID = ? AND A.Type = ? ORDER BY A.ID
            """, [SQLValue(weaponID), .text(kind.rawValue)])
    }
}

extension WeaponTree {
    /// The weapon that upgrades into `id`, if any.
    static func parent(of id: Weapon.ID) -> Weapon.ID? {
        parents[id]
    }

    private static let parents: [Int: Int] = {
        var parents: [Int: Int] = [:]
        for (parent, children) in upgrades {
            for child in children {
                parents[child] = parent
            }
        }
        return parents
    }()
}
