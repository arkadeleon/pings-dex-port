//
//  PalicoWeapon.swift
//  MH4 Dex
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation
import MHDexKit

/// A Palico weapon's damage type, `DB_FelyWpn.Part`.
enum PalicoWeaponPart: Int, CaseIterable, Sendable {
    case cutting = 21
    case blunt = 22

    var title: String {
        switch self {
        case .cutting: String(localized: "Cutting")
        case .blunt: String(localized: "Blunt")
        }
    }

    var iconName: String {
        "Wpn_\(rawValue)01"
    }
}

/// A Palico weapon from `DB_FelyWpn` with its name and element, in `FelyWpn_ID` order.
struct PalicoWeapon: RowDecodable, Hashable, Sendable {
    let id: Int
    let name: String
    let part: PalicoWeaponPart
    let rarity: Int
    let meleeAttack: Int
    let rangedAttack: Int
    /// `ID_Wpn_SpAtk` 1–5 (icon `Stat_nn`), or `nil` for none (−1).
    let specialAttackID: Int?
    let specialAttackName: String
    let specialAttackPoints: Int
    let affinity: Double
    let defense: Int
    let price: Int
    /// The picture's name in `EquipmentImages.xcassets`.
    let imageName: String

    var iconName: String {
        String(format: "Wpn_%02d%02d", part.rawValue, rarity)
    }

    var specialAttackText: String {
        specialAttackID == nil ? "" : "\(specialAttackName) \(specialAttackPoints)"
    }

    var specialAttackIconName: String? {
        specialAttackID.map { String(format: "Stat_%02d", $0) }
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("FelyWpn_ID")
        name = try row.string("FelyWpn_Name")
        part = PalicoWeaponPart(rawValue: try row.int("Part")) ?? .cutting
        rarity = try row.int("Rare")
        meleeAttack = try row.int("AtkD")
        rangedAttack = try row.int("AtkI")
        let specialAttackID = try row.int("SpAtk1_ID")
        self.specialAttackID = specialAttackID > 0 ? specialAttackID : nil
        specialAttackName = try row.string("SpAtk_Name")
        specialAttackPoints = try row.int("SpAtk1_Pt")
        affinity = try row.double("Affinity")
        defense = try row.int("Def")
        price = try row.int("Price")
        imageName = try row.string("ImgFile")
    }
}

enum PalicoWeaponQueries {
    static let sections = [PalicoMaterial.section(autosaveName: "PalicoWeaponDetail.materials")]

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [PalicoWeapon] {
        try await database.fetch(PalicoWeapon.self, select(language) + " WHERE A.FelyWpn_ID > 0 ORDER BY A.FelyWpn_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> PalicoWeapon? {
        try await database.fetchFirst(PalicoWeapon.self, select(language) + " WHERE A.FelyWpn_ID = ?", [SQLValue(id)])
    }

    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let weapon = try await find(id, in: database, language: language) else { return nil }
        var detail = EntryDetail(iconName: weapon.iconName, title: weapon.name)
        detail.badges = [BadgeView.rarity(weapon.rarity), weapon.part.title]
        detail.stats = [
            (String(localized: "DirectAtk", table: "Dex"), String(weapon.meleeAttack)),
            (String(localized: "IndirectAtk", table: "Dex"), String(weapon.rangedAttack)),
            (String(localized: "Affinity", table: "Dex"), NumberText.percentOrDash(weapon.affinity)),
            (String(localized: "SpAtk", table: "Dex"), weapon.specialAttackText.isEmpty ? "–" : weapon.specialAttackText),
            (String(localized: "Defense", table: "Dex"), NumberText.signedOrDash(weapon.defense)),
            (String(localized: "ProducePx", table: "Dex"), weapon.price.formatted()),
        ]
        detail.pictures = [(weapon.imageName, nil)]
        detail.rows["Materials"] = try await PalicoMaterial.rows(
            table: "DB_ItmtoFelyWpn",
            key: "FelyWpn_ID",
            id: id,
            in: database,
            language: language
        )
        return detail
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.FelyWpn_ID, B.\(language.column("FelyWpn_Name_")) AS FelyWpn_Name, Part, Rare,
               AtkD, AtkI, SpAtk1_ID, C.\(language.column("Wpn_SpAtk_")) AS SpAtk_Name, SpAtk1_Pt,
               Affinity, Def, Price, ImgFile
        FROM DB_FelyWpn AS A
        JOIN ID_FelyWpn_Name AS B ON A.FelyWpn_ID = B.FelyWpn_ID
        JOIN ID_Wpn_SpAtk AS C ON A.SpAtk1_ID = C.Wpn_SpAtk_ID
        """
    }
}

/// The forging materials of a Palico weapon (`DB_ItmtoFelyWpn`) or armor piece (`DB_ItmtoFelyAmr`).
enum PalicoMaterial {
    static func section(autosaveName: String) -> DetailSectionSpec {
        DetailSectionSpec(id: "Materials", title: String(localized: "Produce", table: "Dex"), columns: [
            .name("Item", title: String(localized: "Item", table: "Dex"), width: 200),
            .number("Qty", title: String(localized: "Quantity", table: "Dex")),
        ], autosaveName: autosaveName)
    }

    static func rows(table: String, key: String, id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [DetailRow] {
        try await database.rows("""
            SELECT A.Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, Qty
            FROM \(table) AS A JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.\(key) = ? ORDER BY A.ID
            """, [SQLValue(id)]).enumerated().map { index, row throws(DatabaseError) in
            let itemID = try row.int("Itm_ID")
            return DetailRow(
                index: index,
                values: [.icon(String(format: "Itm_%04d", itemID), try row.string("Itm_Name")), .number(try row.int("Qty"))],
                links: [0 : Destination(module: .item, entryID: itemID)]
            )
        }
    }
}
