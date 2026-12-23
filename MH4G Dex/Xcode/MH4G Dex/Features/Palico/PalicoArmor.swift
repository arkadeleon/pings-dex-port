//
//  PalicoArmor.swift
//  MH4G Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation
import MHDexKit

/// A Palico armor piece's part, `DB_FelyAmr.Part`.
enum PalicoArmorPart: Int, CaseIterable, Sendable {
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

/// A Palico armor piece from `DB_FelyAmr`, in `FelyAmr_ID` order.
struct PalicoArmor: RowDecodable, Hashable, Sendable {
    let id: Int
    let name: String
    let part: PalicoArmorPart
    let rarity: Int
    let defense: Int
    /// Fire, water, thunder, ice and dragon.
    let resistances: [Int]
    /// `ID_FelyAmr_Target` 1–5 for headpieces, or `nil` (−1) for body pieces.
    let targetID: Int?
    let targetName: String
    let hp: Int
    let price: Int
    /// The picture's name in `EquipmentImages.xcassets`.
    let imageName: String

    var iconName: String {
        String(format: "Amr_%02d%02d", part.rawValue, rarity)
    }

    var targetText: String {
        targetID == nil ? "–" : targetName
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("FelyAmr_ID")
        name = try row.string("FelyAmr_Name")
        part = PalicoArmorPart(rawValue: try row.int("Part")) ?? .head
        rarity = try row.int("Rare")
        defense = try row.int("Def")
        var resistances: [Int] = []
        for column in ["Res_Fire", "Res_Water", "Res_Thunder", "Res_Ice", "Res_Dragon"] {
            resistances.append(try row.int(column))
        }
        self.resistances = resistances
        let targetID = try row.int("Target_ID")
        self.targetID = targetID > 0 ? targetID : nil
        targetName = try row.string("Target_Name")
        hp = try row.int("HP")
        price = try row.int("Price")
        imageName = try row.string("ImgFile")
    }
}

enum PalicoArmorQueries {
    static let sections = [PalicoMaterial.section(autosaveName: "PalicoArmorDetail.materials")]

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [PalicoArmor] {
        try await database.fetch(PalicoArmor.self, select(language) + " WHERE A.FelyAmr_ID > 0 ORDER BY A.FelyAmr_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> PalicoArmor? {
        try await database.fetchFirst(PalicoArmor.self, select(language) + " WHERE A.FelyAmr_ID = ?", [SQLValue(id)])
    }

    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let armor = try await find(id, in: database, language: language) else { return nil }
        var detail = EntryDetail(iconName: armor.iconName, title: armor.name)
        detail.badges = [BadgeView.rarity(armor.rarity), armor.part.title]
        detail.stats = [
            (String(localized: "Defense", table: "Dex"), NumberText.dashForZero(armor.defense)),
            (String(localized: "Resistances"), zip(ResistanceShade.titles, armor.resistances).map { "\($0.0) \(NumberText.signedOrDash($0.1))" }.joined(separator: ", ")),
            (String(localized: "Target", table: "Dex"), armor.targetText),
            (String(localized: "HP"), NumberText.signedOrDash(armor.hp)),
            (String(localized: "ProducePx", table: "Dex"), armor.price.formatted()),
        ]
        detail.statViews[1] = .resistances(armor.resistances, isPalico: true)
        detail.pictures = [(armor.imageName, nil)]
        detail.rows["Materials"] = try await PalicoMaterial.rows(
            table: "DB_ItmtoFelyAmr",
            key: "FelyAmr_ID",
            id: id,
            in: database,
            language: language
        )
        return detail
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.FelyAmr_ID, B.\(language.column("FelyAmr_Name_")) AS FelyAmr_Name, Part, Rare, Def,
               Res_Fire, Res_Water, Res_Thunder, Res_Ice, Res_Dragon,
               Target_ID, C.\(language.column("FelyAmr_Target_")) AS Target_Name, HP, Price, ImgFile
        FROM DB_FelyAmr AS A
        JOIN ID_FelyAmr_Name AS B ON A.FelyAmr_ID = B.FelyAmr_ID
        JOIN ID_FelyAmr_Target AS C ON A.Target_ID = C.FelyAmr_Target_ID
        """
    }
}
