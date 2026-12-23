//
//  Armor.swift
//  MH4G Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation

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

    /// A rarity-1 piece of the part, matching the filter's part icons.
    var iconName: String {
        String(format: "Amr_%02d01", rawValue)
    }
}

/// Who can wear a piece: `BorG` is 0 for both, 1 for blademasters and 2 for gunners; `MorF` is
/// 0 for both, 1 for men and 2 for women.
enum ArmorWearer {
    static func classTitle(_ borG: Int) -> String? {
        switch borG {
        case 1: String(localized: "Blademaster")
        case 2: String(localized: "Gunner")
        default: nil
        }
    }

    /// Great sword icon for blademasters, bow icon for gunners.
    static func classIconName(_ borG: Int) -> String {
        switch borG {
        case 1: "Wpn_0101"
        case 2: "Wpn_1401"
        default: ""
        }
    }

    static func genderTitle(_ morF: Int) -> String? {
        switch morF {
        case 1: String(localized: "Male")
        case 2: String(localized: "Female")
        default: nil
        }
    }

    static func genderIconName(_ morF: Int) -> String {
        morF == 1 || morF == 2 ? "Gender_\(morF)" : ""
    }
}

/// An armor piece from `DB_Amr`.
struct Armor: RowDecodable, Hashable {
    let id: Int
    let name: String
    let part: ArmorPart
    /// `BorG`: 0 both, 1 blademaster, 2 gunner.
    let classRestriction: Int
    /// `MorF`: 0 both, 1 male, 2 female.
    let genderRestriction: Int
    let rarity: Int
    let slots: Int
    let defense: Int
    let maxDefense: Int
    /// Fire, water, thunder, ice and dragon, in column order.
    let resistances: [Int]
    let price: Int
    /// The set picture shared by a set's pieces (`Amr_ImgFile`).
    let setImage: String
    /// The skill trees the piece has points in, for the skill tree filter.
    var skillTreeIDs: Set<Int> = []

    static let rarities = 1...10

    /// `Amr_<part><rarity>`, matching `GameImages.xcassets/Armor`.
    var iconName: String {
        String(format: "Amr_%02d%02d", part.rawValue, rarity)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Amr_ID")
        name = try row.string("Amr_Name")
        let partID = try row.int("Part")
        guard let part = ArmorPart(rawValue: partID) else {
            throw DatabaseError.typeMismatch(column: "Part", expected: "an armor part, 1–5", actual: SQLValue(partID))
        }
        self.part = part
        classRestriction = try row.int("BorG")
        genderRestriction = try row.int("MorF")
        rarity = try row.int("Rare")
        slots = try row.int("Slot")
        defense = try row.int("Def")
        maxDefense = try row.int("MaxDef")
        resistances = try ["Res_Fire", "Res_Water", "Res_Thunder", "Res_Ice", "Res_Dragon"].map { column throws(DatabaseError) in
            try row.int(column)
        }
        price = try row.int("Price")
        setImage = try row.string("Amr_ImgFile")
    }
}

/// Queries for `DB_Amr` and its skill tree filter options.
enum ArmorQueries {
    /// Every piece in ID order (`Amr_ID > 0`), populated with the skill trees each has points in.
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Armor] {
        var armor = try await database.fetch(Armor.self, select(language) + " WHERE A.Amr_ID > 0 ORDER BY A.Amr_ID")
        var trees: [Int : Set<Int>] = [:]
        for row in try await database.rows("SELECT Amr_ID, SklTree_ID FROM DB_SklTreetoAmr WHERE Amr_ID > 0") {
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

    /// The pieces of `armor`'s set: the run of consecutive IDs that share its set picture.
    static func set(of armor: Armor, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Armor] {
        let sharing = try await database.fetch(
            Armor.self,
            select(language) + " WHERE A.Amr_ImgFile = ? AND A.Amr_ID > 0 ORDER BY A.Amr_ID",
            [.text(armor.setImage)]
        )
        guard let index = sharing.firstIndex(where: { $0.id == armor.id }) else { return [armor] }
        var start = index
        var end = index
        while start > 0, sharing[start - 1].id == sharing[start].id - 1 { start -= 1 }
        while end < sharing.count - 1, sharing[end + 1].id == sharing[end].id + 1 { end += 1 }
        return Array(sharing[start...end])
    }

    /// Every skill tree from `ID_SklTree_Name`, excluding the `"---"` placeholder row (`-1`).
    static func skillTreeOptions(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [FilterGroup.Option] {
        try await database.rows(
            "SELECT SklTree_ID, \(language.column("SklTree_Name_")) AS Name FROM ID_SklTree_Name WHERE SklTree_ID > 0 ORDER BY SklTree_ID"
        ).map { row throws(DatabaseError) in
            FilterGroup.Option(value: try row.int("SklTree_ID"), title: try row.string("Name"))
        }
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.Amr_ID, B.\(language.column("Amr_Name_")) AS Amr_Name, BorG, MorF, Rare, Part, Slot, Def, MaxDef,
               Res_Fire, Res_Water, Res_Thunder, Res_Ice, Res_Dragon, Price, Amr_ImgFile
        FROM DB_Amr AS A JOIN ID_Amr_Name AS B ON A.Amr_ID = B.Amr_ID
        """
    }
}

/// The tables of an armor piece's detail: its skill points, materials, and the other pieces of
/// its set.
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
            .name("SkillTree", title: String(localized: "SkillTree", table: "Dex"), width: 180),
            .number("Pt", title: String(localized: "Point", table: "Dex")),
        ]
        case .materials: [
            .name("Item", title: String(localized: "Item", table: "Dex"), width: 180),
            .number("Qty", title: String(localized: "Quantity", table: "Dex")),
        ]
        case .set: [
            .name("Armor", title: String(localized: "Armor", table: "Dex"), width: 180),
            .number("Def", title: String(localized: "Defense", table: "Dex")),
            .number("MaxDef", title: String(localized: "MaxDefense", table: "Dex"), width: 64),
            .number("Slot", title: String(localized: "Slot", table: "Dex")),
        ]
        }
    }

    /// The section's rows for `armor`; `set` is its set's pieces.
    func rows(for armor: Armor, set: [Armor], in database: Database, language: GameLanguage) async throws(DatabaseError) -> [DetailRow] {
        switch self {
        case .skills:
            return try await database.rows("""
                SELECT A.SklTree_ID, B.\(language.column("SklTree_Name_")) AS SklTree_Name, Pt
                FROM DB_SklTreetoAmr AS A JOIN ID_SklTree_Name AS B ON A.SklTree_ID = B.SklTree_ID
                WHERE A.Amr_ID = ? ORDER BY A.ID
                """, [SQLValue(armor.id)]).enumerated().map { index, row throws(DatabaseError) in
                DetailRow(
                    index: index,
                    values: [.text(try row.string("SklTree_Name")), .signedNumber(try row.int("Pt"))],
                    links: [0 : Destination(module: .skill, entryID: try row.int("SklTree_ID"))]
                )
            }
        case .materials:
            return try await database.rows("""
                SELECT A.Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, Qty
                FROM DB_ItmtoAmr AS A JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
                WHERE A.Amr_ID = ? ORDER BY A.ID
                """, [SQLValue(armor.id)]).enumerated().map { index, row throws(DatabaseError) in
                let itemID = try row.int("Itm_ID")
                return DetailRow(
                    index: index,
                    values: [.icon(String(format: "Itm_%04d", itemID), try row.string("Itm_Name")), .number(try row.int("Qty"))],
                    links: [0 : Destination(module: .item, entryID: itemID)]
                )
            }
        case .set:
            return set.enumerated().map { index, piece in
                DetailRow(
                    index: index,
                    values: [.icon(piece.iconName, piece.name), .number(piece.defense), .number(piece.maxDefense), .dashedNumber(piece.slots)],
                    links: piece.id == armor.id ? [:] : [0 : Destination(module: .armor, entryID: piece.id)],
                    styles: piece.id == armor.id ? [0 : TableCellStyle(isBold: true)] : [:]
                )
            }
        }
    }
}
