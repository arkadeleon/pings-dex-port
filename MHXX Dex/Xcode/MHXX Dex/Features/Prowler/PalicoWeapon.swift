//
//  PalicoWeapon.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/13.
//

import Foundation

/// A Palico weapon's damage type: `DB_PeliWpn.Part` 21 (cutting) or 22 (blunt).
///
/// The Windows app shows these only as the icon checkboxes `Wpn_2101` and `Wpn_2201`, so the names
/// are app strings.
nonisolated enum PalicoWeaponPart: Int, CaseIterable, Identifiable, Hashable, Sendable {
    case cutting = 21
    case blunt = 22

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .cutting: "Cutting"
        case .blunt: "Blunt"
        }
    }

    /// The rarity-1 icon, which the Windows app puts on the part checkbox.
    var iconName: String {
        "Wpn_\(rawValue)01"
    }
}

/// A Palico weapon's single sharpness level (`DB_PeliWpn.Sharp_ID`, 1 red … 7 purple).
///
/// The Windows app draws it as a 35 × 10 bar in the colors of the hunter gauge.
nonisolated struct PalicoSharpness: Hashable, Sendable {
    let level: Int

    var title: LocalizedStringResource {
        switch level {
        case 1: "Red"
        case 2: "Orange"
        case 3: "Yellow"
        case 4: "Green"
        case 5: "Blue"
        case 6: "White"
        case 7: "Purple"
        default: "\(level)"
        }
    }
}

/// A Palico weapon from `DB_PeliWpn`, mirroring form `g`'s list query.
nonisolated struct PalicoWeapon: RowDecodable, Identifiable, Hashable {
    /// One of a weapon's two attacks. Melee (`AtkD`) and ranged (`AtkI`, the boomerang) share the
    /// weapon's special attack but have their own affinity and special attack points.
    struct Attack: Hashable, Sendable {
        let attack: Int
        /// 0–1, e.g. −0.05.
        let affinity: Double
        let specialAttackPoints: Int
    }

    let id: Int
    let name: String
    let part: PalicoWeaponPart
    let rarity: Int
    /// `ID_PeliWpn_Type`: Balanced, Close Range or Boomerang.
    let type: String
    let sharpness: PalicoSharpness
    /// `ID_Wpn_SpAtk` (1–9, icon `Stat_nn`), or `nil` for none (−1).
    let specialAttackID: Int?
    let melee: Attack
    let ranged: Attack
    let defense: Int
    let price: Int

    var iconName: String {
        String(format: "Wpn_%02d%02d", part.rawValue, rarity)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("PeliWpn_ID")
        name = try row.string("PeliWpn_Name")
        part = PalicoWeaponPart(rawValue: try row.int("Part")) ?? .cutting
        rarity = try row.int("Rare")
        type = try row.string("PeliWpn_Type")
        sharpness = PalicoSharpness(level: try row.int("Sharp_ID"))
        let specialAttackID = try row.int("SpAtk_ID")
        self.specialAttackID = specialAttackID > 0 ? specialAttackID : nil
        melee = Attack(
            attack: try row.int("AtkD"),
            affinity: try row.double("AtkD_Affinity"),
            specialAttackPoints: try row.int("AtkD_SpAtkPt")
        )
        ranged = Attack(
            attack: try row.int("AtkI"),
            affinity: try row.double("AtkI_Affinity"),
            specialAttackPoints: try row.int("AtkI_SpAtkPt")
        )
        defense = try row.int("Def")
        price = try row.int("Price")
    }

    /// Mirrors form `g`'s list query with both part checkboxes checked and no name search.
    /// The port applies the part filter and the search in memory.
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [PalicoWeapon] {
        try await database.query(select(language) + " WHERE A.PeliWpn_ID > 0 ORDER BY A.PeliWpn_ID")
    }

    static func find(_ id: PalicoWeapon.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> PalicoWeapon? {
        try await database.queryFirst(select(language) + " WHERE A.PeliWpn_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.PeliWpn_ID, C.\(language.column(prefix: "PeliWpn_Name_")) AS PeliWpn_Name, Part, Rare,
               B.\(language.column(prefix: "PeliWpn_Type_")) AS PeliWpn_Type, Sharp_ID, SpAtk_ID,
               AtkD, AtkD_Affinity, AtkD_SpAtkPt, AtkI, AtkI_Affinity, AtkI_SpAtkPt, Def, Price
        FROM DB_PeliWpn AS A
        JOIN ID_PeliWpn_Type AS B ON A.PeliWpn_Type_ID = B.PeliWpn_Type_ID
        JOIN ID_PeliWpn_Name AS C ON A.PeliWpn_ID = C.PeliWpn_ID
        """
    }
}

/// One crafting material of a Palico weapon (`DB_ItmtoPeliWpn`) or armor piece (`DB_ItmtoPeliAmr`).
nonisolated struct PalicoMaterial: RowDecodable, Identifiable, Hashable {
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

    /// Mirrors the Windows app's per-weapon material query.
    static func all(forWeapon weaponID: PalicoWeapon.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [PalicoMaterial] {
        try await all(table: "DB_ItmtoPeliWpn", key: "PeliWpn_ID", id: weaponID, in: database, language: language)
    }

    /// Mirrors the Windows app's per-piece material query.
    static func all(forArmor armorID: PalicoArmor.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [PalicoMaterial] {
        try await all(table: "DB_ItmtoPeliAmr", key: "PeliAmr_ID", id: armorID, in: database, language: language)
    }

    private static func all(table: String, key: String, id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [PalicoMaterial] {
        try await database.query("""
            SELECT A.ID, A.Itm_ID, B.\(language.column(prefix: "Itm_Name_")) AS Itm_Name, Qty
            FROM \(table) AS A JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.\(key) = ? ORDER BY A.ID
            """, [SQLValue(id)])
    }
}
