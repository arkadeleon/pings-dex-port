//
//  PalicoArmor.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation
import MHDexKit

/// A Buddy armor piece's companion and slot (`DB_PaliAmr.Part`).
enum BuddyArmorPart: Int, CaseIterable, Sendable {
    case palicoHead = 11
    case palicoBody = 12
    case palamuteHead = 21
    case palamuteBody = 22

    var title: String {
        switch self {
        case .palicoHead: String(localized: "Palico — Head")
        case .palicoBody: String(localized: "Palico — Body")
        case .palamuteHead: String(localized: "Palamute — Head")
        case .palamuteBody: String(localized: "Palamute — Body")
        }
    }

    var iconName: String {
        "Amr_\(rawValue)01"
    }

    var picturePrefix: String {
        rawValue < 20 ? "ota_Amr" : "otd_Amr"
    }
}

/// A Palico or Palamute armor piece from `DB_PaliAmr`.
struct PalicoArmor: RowDecodable, Hashable, Sendable {
    let id: Int
    let name: String
    let part: BuddyArmorPart
    let rarity: Int
    let tex: Int
    let defense: Int
    /// Fire, Water, Thunder, Ice, and Dragon.
    let resistances: [Int]
    let price: Int

    var iconName: String {
        String(format: "Amr_%02d%02d", part.rawValue, rarity)
    }

    var pictureName: String {
        String(format: "%@_%03d", part.picturePrefix, tex)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("PaliAmr_ID")
        name = try row.string("PaliAmr_Name")
        part = BuddyArmorPart(rawValue: try row.int("Part")) ?? .palicoHead
        rarity = try row.int("Rare")
        tex = try row.int("Tex")
        defense = try row.int("Def")
        var resistances: [Int] = []
        for column in ["Res_Fire", "Res_Water", "Res_Thunder", "Res_Ice", "Res_Dragon"] {
            resistances.append(try row.int(column))
        }
        self.resistances = resistances
        price = try row.int("Price")
    }
}

/// Queries and detail loader for `DB_PaliAmr`.
enum PalicoArmorQuery {
    static let rarities = 1...10

    static let sections: [DetailSectionSpec] = [
        BuddyMaterialQuery.section(autosaveName: "PalicoArmorDetail.materials"),
    ]

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [PalicoArmor] {
        try await database.fetch(PalicoArmor.self, select(language) + " WHERE A.Valid = 1 ORDER BY A.PaliAmr_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> PalicoArmor? {
        try await database.fetchFirst(PalicoArmor.self, select(language) + " WHERE A.PaliAmr_ID = ?", [SQLValue(id)])
    }

    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let armor = try await find(id, in: database, language: language) else {
            return nil
        }
        let resistanceText = zip(ResistanceShade.titles, armor.resistances)
            .map { "\($0.0) \(NumberText.signedOrDash($0.1))" }
            .joined(separator: ", ")

        var detail = EntryDetail(
            iconName: armor.iconName,
            title: armor.name,
            badges: [BadgeView.rarity(armor.rarity), armor.part.title],
            stats: [
                (String(localized: "Defense", table: "Dex"), NumberText.dashForZero(armor.defense)),
                (String(localized: "Resistances"), resistanceText),
                (String(localized: "ProducePx", table: "Dex"), armor.price.formatted()),
            ],
            pictures: [(armor.pictureName, nil)]
        )
        detail.statViews[1] = .resistances(armor.resistances, isPalico: true)
        detail.rows["Materials"] = try await BuddyMaterialQuery.rows(
            table: "DB_ItmtoPaliAmr",
            key: "PaliAmr_ID",
            id: id,
            in: database,
            language: language
        )
        return detail
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.PaliAmr_ID, B.\(language.column("PaliAmr_Name_")) AS PaliAmr_Name,
               A.Part, A.Rare, A.Tex, A.Def,
               A.Res_Fire, A.Res_Water, A.Res_Thunder, A.Res_Ice, A.Res_Dragon, A.Price
        FROM DB_PaliAmr AS A
        JOIN ID_PaliAmr_Name AS B ON A.PaliAmr_ID = B.PaliAmr_ID
        """
    }
}
