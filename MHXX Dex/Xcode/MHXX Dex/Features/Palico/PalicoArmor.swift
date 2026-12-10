//
//  PalicoArmor.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/18.
//

import DexAppKit
import Foundation
import MHDexKit

/// A Palico armor piece's part, `DB_PeliAmr.Part`. The exe shows these only as the icon
/// checkboxes `Amr_1101` and `Amr_1201`, so the names are app strings.
nonisolated enum PalicoArmorPart: Int, CaseIterable, Sendable {
    case head = 11
    case body = 12

    var title: String {
        switch self {
        case .head: String(localized: "Head")
        case .body: String(localized: "Body")
        }
    }

    var iconName: String {
        "Amr_\(rawValue)01"
    }
}

/// A Palico armor piece from form `u`'s list query, in `PeliAmr_ID` order.
nonisolated struct PalicoArmor: RowDecodable, Hashable, Sendable {
    let id: Int
    let name: String
    let part: PalicoArmorPart
    let rarity: Int
    let defense: Int
    /// Fire, water, thunder, ice and dragon.
    let resistances: [Int]
    let price: Int
    /// The picture's name in `EquipmentImages.xcassets`.
    let imageName: String

    var iconName: String {
        String(format: "Amr_%02d%02d", part.rawValue, rarity)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("PeliAmr_ID")
        name = try row.string("PeliAmr_Name")
        part = PalicoArmorPart(rawValue: try row.int("Part")) ?? .head
        rarity = try row.int("Rare")
        defense = try row.int("Def")
        var resistances: [Int] = []
        for column in ["Res_Fire", "Res_Water", "Res_Thunder", "Res_Ice", "Res_Dragon"] {
            resistances.append(try row.int(column))
        }
        self.resistances = resistances
        price = try row.int("Price")
        imageName = try row.string("ImgFile")
    }

    /// Form `u`'s list with both part boxes on and no name search; the port applies those in
    /// memory.
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [PalicoArmor] {
        try await database.fetch(PalicoArmor.self, select(language) + " WHERE A.PeliAmr_ID > 0 ORDER BY A.PeliAmr_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> PalicoArmor? {
        try await database.fetchFirst(PalicoArmor.self, select(language) + " WHERE A.PeliAmr_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.PeliAmr_ID, B.\(language.column("PeliAmr_Name_")) AS PeliAmr_Name, Part, Rare, Def,
               Res_Fire, Res_Water, Res_Thunder, Res_Ice, Res_Dragon, Price, ImgFile
        FROM DB_PeliAmr AS A
        JOIN ID_PeliAmr_Name AS B ON A.PeliAmr_ID = B.PeliAmr_ID
        """
    }

    // MARK: Detail

    static let sections = [PalicoMaterial.section(autosaveName: "PalicoArmorDetail.materials")]

    /// Form `u`'s detail: the list row's values, the picture, and the materials.
    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let armor = try await find(id, in: database, language: language) else { return nil }
        var detail = EntryDetail(iconName: armor.iconName, title: armor.name)
        detail.badges = [BadgeView.rarity(armor.rarity), armor.part.title]
        detail.stats = [
            (String(localized: "Defense", table: "Dex"), NumberText.dashForZero(armor.defense)),
            (String(localized: "Resistances"), zip(ResistanceShade.titles, armor.resistances).map { "\($0.0) \(NumberText.signedOrDash($0.1))" }.joined(separator: ", ")),
            (String(localized: "ProducePx", table: "Dex"), armor.price.formatted()),
        ]
        detail.statViews[1] = .resistances(armor.resistances, isPalico: true)
        detail.pictures = [(armor.imageName, nil)]
        detail.rows["Materials"] = try await PalicoMaterial.rows(table: "DB_ItmtoPeliAmr", key: "PeliAmr_ID", id: id, in: database, language: language)
        return detail
    }
}
