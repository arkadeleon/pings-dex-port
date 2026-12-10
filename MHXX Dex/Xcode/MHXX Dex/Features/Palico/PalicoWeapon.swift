//
//  PalicoWeapon.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/18.
//

import DexAppKit
import Foundation
import MHDexKit

/// A Palico weapon's damage type, `DB_PeliWpn.Part`. The exe shows these only as the icon
/// checkboxes `Wpn_2101` and `Wpn_2201`, so the names are app strings.
nonisolated enum PalicoWeaponPart: Int, CaseIterable, Sendable {
    case cutting = 21
    case blunt = 22

    var title: String {
        switch self {
        case .cutting: String(localized: "Cutting")
        case .blunt: String(localized: "Blunt")
        }
    }

    /// The rarity-1 icon, which the exe puts on the part checkbox.
    var iconName: String {
        "Wpn_\(rawValue)01"
    }
}

/// A Palico weapon from form `g`'s list query: `DB_PeliWpn` with its name and type, in
/// `PeliWpn_ID` order.
nonisolated struct PalicoWeapon: RowDecodable, Hashable, Sendable {
    /// Melee (`AtkD`) or ranged (`AtkI`, the boomerang) attack. Both share the weapon's
    /// special attack but have their own affinity and special attack points.
    struct Attack: Hashable, Sendable {
        let attack: Int
        /// 0–1, such as −0.05.
        let affinity: Double
        let specialAttackPoints: Int
    }

    let id: Int
    let name: String
    let part: PalicoWeaponPart
    let rarity: Int
    /// `ID_PeliWpn_Type`: Balanced, Close Range or Boomerang.
    let type: String
    /// `Sharp_ID`, one color from 1 (red) to 7 (purple).
    let sharpnessLevel: Int
    /// `ID_Wpn_SpAtk` 1–9 (icon `Stat_nn`), or `nil` for none (−1).
    let specialAttackID: Int?
    let specialAttackName: String
    let melee: Attack
    let ranged: Attack
    let defense: Int
    let price: Int
    /// The picture's name in `EquipmentImages.xcassets`.
    let imageName: String

    var iconName: String {
        String(format: "Wpn_%02d%02d", part.rawValue, rarity)
    }

    var sharpness: Sharpness {
        Sharpness(level: sharpnessLevel)
    }

    /// The exe's Sp.Atk cells, which its data layer fills with the attack's name and points
    /// only when the weapon has one: 2 weapons store points without one and show nothing.
    func specialAttackText(_ attack: Attack) -> String {
        specialAttackID == nil ? "" : "\(specialAttackName) \(attack.specialAttackPoints)"
    }

    var specialAttackIconName: String? {
        specialAttackID.map { String(format: "Stat_%02d", $0) }
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("PeliWpn_ID")
        name = try row.string("PeliWpn_Name")
        part = PalicoWeaponPart(rawValue: try row.int("Part")) ?? .cutting
        rarity = try row.int("Rare")
        type = try row.string("PeliWpn_Type")
        sharpnessLevel = try row.int("Sharp_ID")
        let specialAttackID = try row.int("SpAtk_ID")
        self.specialAttackID = specialAttackID > 0 ? specialAttackID : nil
        specialAttackName = try row.string("SpAtk_Name")
        melee = Attack(attack: try row.int("AtkD"), affinity: try row.double("AtkD_Affinity"), specialAttackPoints: try row.int("AtkD_SpAtkPt"))
        ranged = Attack(attack: try row.int("AtkI"), affinity: try row.double("AtkI_Affinity"), specialAttackPoints: try row.int("AtkI_SpAtkPt"))
        defense = try row.int("Def")
        price = try row.int("Price")
        imageName = try row.string("ImgFile")
    }

    /// Form `g`'s list with both part boxes on and no name search; the port applies those in
    /// memory.
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [PalicoWeapon] {
        try await database.fetch(PalicoWeapon.self, select(language) + " WHERE A.PeliWpn_ID > 0 ORDER BY A.PeliWpn_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> PalicoWeapon? {
        try await database.fetchFirst(PalicoWeapon.self, select(language) + " WHERE A.PeliWpn_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.PeliWpn_ID, C.\(language.column("PeliWpn_Name_")) AS PeliWpn_Name, Part, Rare, B.\(language.column("PeliWpn_Type_")) AS PeliWpn_Type,
               Sharp_ID, SpAtk_ID, D.\(language.column("Wpn_SpAtk_")) AS SpAtk_Name,
               AtkD, AtkD_Affinity, AtkD_SpAtkPt, AtkI, AtkI_Affinity, AtkI_SpAtkPt, Def, Price, ImgFile
        FROM DB_PeliWpn AS A
        JOIN ID_PeliWpn_Type AS B ON A.PeliWpn_Type_ID = B.PeliWpn_Type_ID
        JOIN ID_PeliWpn_Name AS C ON A.PeliWpn_ID = C.PeliWpn_ID
        JOIN ID_Wpn_SpAtk AS D ON A.SpAtk_ID = D.Wpn_SpAtk_ID
        """
    }

    // MARK: Detail

    static let sections = [
        DetailSectionSpec(id: "Attack", title: String(localized: "Attack", table: "Dex"), columns: [
            // The rows are named Melee and Ranged, so the header stays blank.
            DetailColumn(id: "Kind", title: String(localized: "Attack Type"), width: 100, showsTitle: false),
            .number("Atk", title: String(localized: "Attack", table: "Dex"), width: 50),
            .number("Affinity", title: String(localized: "Affinity", table: "Dex"), width: 60),
            .name("SpAtk", title: String(localized: "SpAtk", table: "Dex"), width: 120),
        ], autosaveName: "PalicoWeaponDetail.attack"),
        PalicoMaterial.section(autosaveName: "PalicoWeaponDetail.materials"),
    ]

    /// Form `g`'s detail: the list row's values, the picture, and the materials.
    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let weapon = try await find(id, in: database, language: language) else { return nil }
        var detail = EntryDetail(iconName: weapon.iconName, title: weapon.name)
        detail.badges = [BadgeView.rarity(weapon.rarity), weapon.part.title, weapon.type]
        detail.stats = [
            (String(localized: "Sharpness", table: "Dex"), SharpnessView.description(of: weapon.sharpness)),
            (String(localized: "Defense", table: "Dex"), NumberText.signedOrDash(weapon.defense)),
            (String(localized: "ProducePx", table: "Dex"), weapon.price.formatted()),
        ]
        detail.statViews[0] = .sharpness(weapon.sharpness, maximumLength: Sharpness.levelLength)
        detail.pictures = [(weapon.imageName, nil)]
        detail.rows["Attack"] = [
            (String(localized: "DirectAtk", table: "Dex"), weapon.melee),
            (String(localized: "IndirectAtk", table: "Dex"), weapon.ranged),
        ].enumerated().map { index, attack in
            let specialAttack = weapon.specialAttackText(attack.1)
            return DetailRow(index: index, values: [
                .text(attack.0), .number(attack.1.attack), .text(NumberText.percentOrDash(attack.1.affinity)),
                weapon.specialAttackIconName.map { .icon($0, specialAttack) } ?? .text(specialAttack),
            ])
        }
        detail.rows["Materials"] = try await PalicoMaterial.rows(table: "DB_ItmtoPeliWpn", key: "PeliWpn_ID", id: id, in: database, language: language)
        return detail
    }
}

/// The materials of a Palico weapon (`DB_ItmtoPeliWpn`) or armor piece (`DB_ItmtoPeliAmr`).
nonisolated enum PalicoMaterial {
    static func section(autosaveName: String) -> DetailSectionSpec {
        DetailSectionSpec(id: "Materials", title: String(localized: "Produce", table: "Dex"), columns: [
            .name("Item", title: String(localized: "Item", table: "Dex"), width: 200),
            .number("Qty", title: String(localized: "Quantity", table: "Dex")),
        ], autosaveName: autosaveName)
    }

    /// Forms `g` and `u`'s material query, ordered by `ID`.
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
                links: [0: Destination(module: .item, entryID: itemID)]
            )
        }
    }
}
