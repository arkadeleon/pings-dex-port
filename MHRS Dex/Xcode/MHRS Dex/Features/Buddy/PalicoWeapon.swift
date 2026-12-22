//
//  PalicoWeapon.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation
import MHDexKit

/// A Buddy weapon's companion and damage type (`DB_PaliWpn.Part`).
enum BuddyWeaponPart: Int, CaseIterable, Sendable {
    case palicoCutting = 21
    case palicoBlunt = 22
    case palamuteCutting = 31
    case palamuteBlunt = 32

    var title: String {
        switch self {
        case .palicoCutting: String(localized: "Palico — Cutting")
        case .palicoBlunt: String(localized: "Palico — Blunt")
        case .palamuteCutting: String(localized: "Palamute — Cutting")
        case .palamuteBlunt: String(localized: "Palamute — Blunt")
        }
    }

    var iconName: String {
        "Wpn_\(rawValue)01"
    }

    var picturePrefix: String {
        rawValue < 30 ? "ota_Wpn" : "otd_Wpn"
    }
}

/// A Palico or Palamute weapon from `DB_PaliWpn`.
struct PalicoWeapon: RowDecodable, Hashable, Sendable {
    let id: Int
    let name: String
    let part: BuddyWeaponPart
    let rarity: Int
    let tex: Int
    let meleeAttack: Int
    let rangedAttack: Int
    /// `ID_Wpn_SpAtk` 1–9 (icon `Stat_nn`), or `nil` for none (−1).
    let specialAttackID: Int?
    let specialAttackName: String
    let specialAttackPoints: Int
    /// −0.3…1.0.
    let affinity: Double
    let defense: Int
    let price: Int

    var iconName: String {
        String(format: "Wpn_%02d%02d", part.rawValue, rarity)
    }

    var pictureName: String {
        String(format: "%@_%03d", part.picturePrefix, tex)
    }

    var specialAttackText: String {
        specialAttackID == nil ? "" : "\(specialAttackName) \(specialAttackPoints)"
    }

    var specialAttackIconName: String? {
        specialAttackID.map { String(format: "Stat_%02d", $0) }
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("PaliWpn_ID")
        name = try row.string("PaliWpn_Name")
        part = BuddyWeaponPart(rawValue: try row.int("Part")) ?? .palicoCutting
        rarity = try row.int("Rare")
        tex = try row.int("Tex")
        meleeAttack = try row.int("AtkD")
        rangedAttack = try row.int("AtkI")
        let spAtkID = try row.int("SpAtk_ID")
        specialAttackID = spAtkID > 0 ? spAtkID : nil
        specialAttackName = try row.string("SpAtk_Name")
        specialAttackPoints = try row.int("SpAtk_Pt")
        affinity = try row.double("Affinity")
        defense = try row.int("Def")
        price = try row.int("Price")
    }
}

/// Queries and detail loader for `DB_PaliWpn`.
enum PalicoWeaponQuery {
    static let rarities = 1...10

    static let sections: [DetailSectionSpec] = [
        BuddyMaterialQuery.section(autosaveName: "PalicoWeaponDetail.materials"),
    ]

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [PalicoWeapon] {
        try await database.fetch(PalicoWeapon.self, select(language) + " WHERE A.Valid = 1 ORDER BY A.PaliWpn_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> PalicoWeapon? {
        try await database.fetchFirst(PalicoWeapon.self, select(language) + " WHERE A.PaliWpn_ID = ?", [SQLValue(id)])
    }

    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let weapon = try await find(id, in: database, language: language) else {
            return nil
        }
        var stats: [(label: String, value: String)] = [
            (String(localized: "DirectAtk", table: "Dex"), NumberText.dashForZero(weapon.meleeAttack)),
            (String(localized: "IndirectAtk", table: "Dex"), NumberText.dashForZero(weapon.rangedAttack)),
            (String(localized: "Affinity", table: "Dex"), NumberText.percentOrDash(weapon.affinity)),
        ]
        if !weapon.specialAttackText.isEmpty {
            stats.append((String(localized: "SpAtk", table: "Dex"), weapon.specialAttackText))
        }
        stats.append((String(localized: "Defense", table: "Dex"), NumberText.signedOrDash(weapon.defense)))
        stats.append((String(localized: "ProducePx", table: "Dex"), weapon.price.formatted()))

        var detail = EntryDetail(
            iconName: weapon.iconName,
            title: weapon.name,
            badges: [BadgeView.rarity(weapon.rarity), weapon.part.title],
            stats: stats,
            pictures: [(weapon.pictureName, nil)]
        )
        detail.rows["Materials"] = try await BuddyMaterialQuery.rows(
            table: "DB_ItmtoPaliWpn",
            key: "PaliWpn_ID",
            id: id,
            in: database,
            language: language
        )
        return detail
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.PaliWpn_ID, B.\(language.column("PaliWpn_Name_")) AS PaliWpn_Name,
               A.Part, A.Rare, A.Tex, A.AtkD, A.AtkI, A.SpAtk_ID,
               C.\(language.column("Wpn_SpAtk_")) AS SpAtk_Name, A.SpAtk_Pt, A.Affinity, A.Def, A.Price
        FROM DB_PaliWpn AS A
        JOIN ID_PaliWpn_Name AS B ON A.PaliWpn_ID = B.PaliWpn_ID
        JOIN ID_Wpn_SpAtk AS C ON A.SpAtk_ID = C.Wpn_SpAtk_ID
        """
    }
}

/// Shared material queries for Buddy weapons (`DB_ItmtoPaliWpn`) and Buddy armor (`DB_ItmtoPaliAmr`).
enum BuddyMaterialQuery {
    static func section(autosaveName: String) -> DetailSectionSpec {
        DetailSectionSpec(id: "Materials", title: String(localized: "Produce", table: "Dex"), columns: [
            .name("Item", title: String(localized: "Item", table: "Dex"), width: 200),
            .number("Qty", title: String(localized: "Quantity", table: "Dex")),
        ], autosaveName: autosaveName)
    }

    static func rows(
        table: String,
        key: String,
        id: Int,
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [DetailRow] {
        try await database.rows("""
            SELECT A.Itm_ID, I.Icon, I.Color, B.\(language.column("Itm_Name_")) AS Itm_Name, A.Qty
            FROM \(table) AS A
            JOIN DB_Itm AS I ON A.Itm_ID = I.Itm_ID
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.\(key) = ?
            ORDER BY A.ID
            """, [SQLValue(id)]).enumerated().map { index, row throws(DatabaseError) in
            let itemID = try row.int("Itm_ID")
            let icon = ItemQuery.iconName(icon: try row.int("Icon"), color: try row.int("Color"))
            return DetailRow(
                index: index,
                values: [.icon(icon, try row.string("Itm_Name")), .number(try row.int("Qty"))],
                links: [0 : Destination(module: .item, entryID: itemID)]
            )
        }
    }
}
