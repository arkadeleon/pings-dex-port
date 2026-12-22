//
//  Armor.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation
import MHDexKit

/// An armor piece's body part (`DB_Amr.Part`).
enum ArmorPart: Int, CaseIterable, Sendable {
    case head = 1
    case chest
    case arms
    case waist
    case legs

    var title: String {
        switch self {
        case .head: String(localized: "Head")
        case .chest: String(localized: "Chest")
        case .arms: String(localized: "Arms")
        case .waist: String(localized: "Waist")
        case .legs: String(localized: "Legs")
        }
    }

    var iconName: String {
        String(format: "Amr_%02d01", rawValue)
    }
}

/// Gender restriction on `DB_Amr.MorF`: 1 male, 2 female, 3 both.
enum ArmorGender {
    static func title(_ morF: Int) -> String? {
        switch morF {
        case 1: String(localized: "Male")
        case 2: String(localized: "Female")
        default: nil
        }
    }

    static func iconName(_ morF: Int) -> String {
        morF == 1 || morF == 2 ? "Gender_\(morF)" : ""
    }

    static func pictureGenders(for morF: Int) -> [Int] {
        switch morF {
        case 1: [1]
        case 2: [2]
        default: [1, 2]
        }
    }
}

/// An armor piece from `DB_Amr`.
struct Armor: RowDecodable, Hashable {
    let id: Int
    let name: String
    let part: ArmorPart
    /// `MorF`: 1 male, 2 female, 3 both.
    let genderRestriction: Int
    /// `Rank`: 1 Low, 2 High, 3 Master.
    let rankID: Int
    let rankName: String
    /// Set grouping ID (`DB_Amr.Series`).
    let series: Int
    /// Equipment picture index (`DB_Amr.Tex`), matching `AmrImg_%03d_M` / `AmrImg_%03d_F`.
    let tex: Int
    let rarity: Int
    let slotLevels: SlotLevels
    let defense: Int
    let maxDefense: Int
    /// Fire, water, thunder, ice, and dragon, aligned with `ResistanceShade`.
    let resistances: [Int]
    let price: Int
    /// Skill tree IDs granted by this piece, for filtering.
    var skillTreeIDs: Set<Int> = []

    /// `Amr_<part><rarity>`.
    var iconName: String {
        String(format: "Amr_%02d%02d", part.rawValue, rarity)
    }

    func pictureName(forGender gender: Int) -> String {
        String(format: "AmrImg_%03d_%@", tex, gender == 1 ? "M" : "F")
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Amr_ID")
        name = try row.string("Amr_Name")
        let partID = try row.int("Part")
        guard let part = ArmorPart(rawValue: partID) else {
            throw DatabaseError.typeMismatch(column: "Part", expected: "an armor part, 1–5", actual: SQLValue(partID))
        }
        self.part = part
        genderRestriction = try row.int("MorF")
        rankID = try row.int("Rank")
        rankName = try row.string("Rank_Name")
        series = try row.int("Series")
        tex = try row.int("Tex")
        rarity = try row.int("Rare")
        slotLevels = SlotLevels(
            try row.int("Slot1"),
            try row.int("Slot2"),
            try row.int("Slot3")
        )
        defense = try row.int("Def")
        maxDefense = try row.int("MaxDef")
        // DB_Amr stores Res_Ice before Res_Thunder; align to Fire, Water, Thunder, Ice, Dragon.
        resistances = try ["Res_Fire", "Res_Water", "Res_Thunder", "Res_Ice", "Res_Dragon"].map { column throws(DatabaseError) in
            try row.int(column)
        }
        price = try row.int("Price")
    }
}

/// Queries for `Armor` rows and same-series sets.
enum ArmorQuery {
    static let rarities = 1...10

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Armor] {
        var armor = try await database.fetch(Armor.self, select(language) + " WHERE A.Valid = 1 ORDER BY A.Amr_ID")
        var trees: [Int : Set<Int>] = [:]
        for row in try await database.rows("SELECT Amr_ID, SklTree_ID FROM DB_SklTreetoAmr") {
            trees[try row.int("Amr_ID"), default: []].insert(try row.int("SklTree_ID"))
        }
        for index in armor.indices {
            armor[index].skillTreeIDs = trees[armor[index].id] ?? []
        }
        return armor
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Armor? {
        try await database.fetchFirst(Armor.self, select(language) + " WHERE A.Amr_ID = ?", [SQLValue(id)])
    }

    static func set(of armor: Armor, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Armor] {
        try await database.fetch(
            Armor.self,
            select(language) + " WHERE A.Valid = 1 AND A.Series = ? ORDER BY A.Part, A.Amr_ID",
            [SQLValue(armor.series)]
        )
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.Amr_ID, B.\(language.column("Amr_Name_")) AS Amr_Name, A.Part, A.MorF, A.Rank,
               R.\(language.column("Rank_")) AS Rank_Name, A.Series, A.Tex, A.Rare,
               A.Slot1, A.Slot2, A.Slot3, A.Def, A.MaxDef,
               A.Res_Fire, A.Res_Water, A.Res_Thunder, A.Res_Ice, A.Res_Dragon, A.Price
        FROM DB_Amr AS A
        JOIN ID_Amr_Name AS B ON A.Amr_ID = B.Amr_ID
        JOIN ID_Rank AS R ON A.Rank = R.Rank_ID
        """
    }
}

/// Detail tables for an armor piece: skills, crafting materials, and same-series set pieces.
enum ArmorDetailSection: CaseIterable, Sendable {
    case skills
    case materials
    case set

    var title: String {
        switch self {
        case .skills: String(localized: "Skill", table: "Dex")
        case .materials: String(localized: "Produce", table: "Dex")
        case .set: String(localized: "Same Set")
        }
    }

    var autosaveName: String {
        "ArmorDetail.\(self)"
    }

    var columns: [DetailColumn] {
        switch self {
        case .skills: [
            .name("SkillTree", title: String(localized: "Skill", table: "Dex"), width: 200),
            .number("Lv", title: String(localized: "Level"), width: 54),
        ]
        case .materials: [
            .name("Item", title: String(localized: "Item", table: "Dex"), width: 200),
            .number("Qty", title: String(localized: "Quantity", table: "Dex")),
        ]
        case .set: [
            .name("Armor", title: String(localized: "Armor", table: "Dex"), width: 190),
            .number("Def", title: String(localized: "Defense", table: "Dex")),
            .number("MaxDef", title: String(localized: "MaxDefense", table: "Dex"), width: 64),
            .text("Slot", title: String(localized: "Slot", table: "Dex"), width: 72),
        ]
        }
    }

    func rows(for armor: Armor, set: [Armor], in database: Database, language: GameLanguage) async throws(DatabaseError) -> [DetailRow] {
        switch self {
        case .skills:
            return try await database.rows("""
                SELECT A.SklTree_ID, T.Color, B.\(language.column("SklTree_Name_")) AS SklTree_Name, A.Pt
                FROM DB_SklTreetoAmr AS A
                JOIN DB_SklTree AS T ON A.SklTree_ID = T.SklTree_ID
                JOIN ID_SklTree_Name AS B ON A.SklTree_ID = B.SklTree_ID
                WHERE A.Amr_ID = ?
                ORDER BY A.ID
                """, [SQLValue(armor.id)]).enumerated().map { index, row throws(DatabaseError) in
                let skillID = try row.int("SklTree_ID")
                let icon = String(format: "SklTree_%02d", try row.int("Color"))
                return DetailRow(
                    index: index,
                    values: [.icon(icon, try row.string("SklTree_Name")), .number(try row.int("Pt"))],
                    links: [0 : Destination(module: .skill, entryID: skillID)]
                )
            }
        case .materials:
            return try await database.rows("""
                SELECT A.Itm_ID, I.Icon, I.Color, B.\(language.column("Itm_Name_")) AS Itm_Name, A.Qty
                FROM DB_ItmtoAmr AS A
                JOIN DB_Itm AS I ON A.Itm_ID = I.Itm_ID
                JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
                WHERE A.Amr_ID = ?
                ORDER BY A.ID
                """, [SQLValue(armor.id)]).enumerated().map { index, row throws(DatabaseError) in
                let itemID = try row.int("Itm_ID")
                let icon = String(format: "Itm_%03d_%02d", try row.int("Icon"), try row.int("Color"))
                return DetailRow(
                    index: index,
                    values: [.icon(icon, try row.string("Itm_Name")), .number(try row.int("Qty"))],
                    links: [0 : Destination(module: .item, entryID: itemID)]
                )
            }
        case .set:
            return set.enumerated().map { index, piece in
                DetailRow(
                    index: index,
                    values: [
                        .icon(piece.iconName, piece.name),
                        .number(piece.defense),
                        .number(piece.maxDefense),
                        .text(piece.slotLevels.text),
                    ],
                    links: piece.id == armor.id ? [:] : [0 : Destination(module: .armor, entryID: piece.id)],
                    styles: piece.id == armor.id ? [0 : TableCellStyle(isBold: true)] : [:]
                )
            }
        }
    }
}
