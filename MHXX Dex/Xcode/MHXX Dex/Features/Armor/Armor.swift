//
//  Armor.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import Foundation

/// An armor piece's body part (`DB_Amr.Part`).
nonisolated enum ArmorPart: Int, CaseIterable, Sendable {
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

    /// A rarity-1 piece of the part, as form `q`'s part checkboxes show it.
    var iconName: String {
        String(format: "Amr_%02d01", rawValue)
    }
}

/// Who can wear a piece: `BorG` is 0 for both, 1 for blademasters and 2 for gunners; `MorF` is
/// 0 for both, 1 for men and 2 for women.
nonisolated enum ArmorWearer {
    static func classTitle(_ borG: Int) -> String? {
        switch borG {
        case 1: String(localized: "Blademaster")
        case 2: String(localized: "Gunner")
        default: nil
        }
    }

    /// Form `q`'s class icon: a great sword for blademasters, a bow for gunners.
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

/// An armor piece from `DB_Amr`, as form `q`'s list shows it.
nonisolated struct Armor: RowDecodable, Hashable {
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
    /// Fire, water, thunder, ice and dragon, in form `q`'s column order.
    let resistances: [Int]
    let price: Int
    /// The set picture, which a set's pieces share (`Amr_ImgFile`).
    let setImage: String
    /// The skill trees the piece has points in, for the skill tree filter.
    var skillTreeIDs: Set<Int> = []

    static let rarities = 1...11

    /// `Amr_<part><rarity>`, as form `q` picks it.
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
        resistances = try ["Res_Fire", "Res_Water", "Res_Thunder", "Res_Ice", "Res_Dragon"].map { column throws(DatabaseError) in try row.int(column) }
        price = try row.int("Price")
        setImage = try row.string("Amr_ImgFile")
    }

    /// Every piece in ID order, as form `q`'s list query loads them (`Amr_ID > 0`), with the
    /// skill trees each has points in.
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Armor] {
        var armor = try await database.fetch(Armor.self, select(language) + " WHERE A.Amr_ID > 0 ORDER BY A.Amr_ID")
        var trees: [Int: Set<Int>] = [:]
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
        let sharing = try await database.fetch(Armor.self, select(language) + " WHERE A.Amr_ImgFile = ? AND A.Amr_ID > 0 ORDER BY A.Amr_ID", [.text(armor.setImage)])
        guard let index = sharing.firstIndex(where: { $0.id == armor.id }) else { return [armor] }
        var start = index, end = index
        while start > 0, sharing[start - 1].id == sharing[start].id - 1 { start -= 1 }
        while end < sharing.count - 1, sharing[end + 1].id == sharing[end].id + 1 { end += 1 }
        return Array(sharing[start...end])
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.Amr_ID, B.\(language.column("Amr_Name_")) AS Amr_Name, BorG, MorF, Rare, Part, Slot, Def, MaxDef,
               Res_Fire, Res_Water, Res_Thunder, Res_Ice, Res_Dragon, Price, Amr_ImgFile
        FROM DB_Amr AS A JOIN ID_Amr_Name AS B ON A.Amr_ID = B.Amr_ID
        """
    }
}

/// Form `q`'s resistance cell colors (its `CellFormatting` handler): a ramp from −7 (red) to
/// +7 (green), indexed by value + 7, with 0 and anything outside the ramp left white. The port
/// leaves 0 unshaded so it reads in dark mode too.
nonisolated enum ResistanceShade {
    private static let ramp: [RGBColor] = [
        RGBColor(249, 92, 123), RGBColor(254, 140, 127), RGBColor(252, 170, 127), RGBColor(255, 195, 127),
        RGBColor(255, 255, 104), RGBColor(255, 235, 150), RGBColor(255, 246, 204),
        .white,
        RGBColor(229, 255, 229), RGBColor(203, 255, 203), RGBColor(172, 255, 172), RGBColor(140, 214, 137),
        RGBColor(108, 184, 105), RGBColor(46, 163, 49), RGBColor(35, 144, 38),
    ]

    static func style(for value: Int) -> TableCellStyle? {
        guard value != 0, (-7...7).contains(value) else { return nil }
        return TableCellStyle(background: ramp[value + 7], textColor: .black)
    }

    /// Form `u`'s shading of Palico armor: the same ramp, with −12…−7 on its reddest step and
    /// 7…10 on its greenest. 0 stays unshaded, as above.
    static func palicoStyle(for value: Int) -> TableCellStyle? {
        guard value != 0, (-12...10).contains(value) else { return nil }
        return TableCellStyle(background: ramp[min(max(value, -7), 7) + 7], textColor: .black)
    }

    /// The five elements' icons, in the resistance columns' order.
    static let iconNames = ["Stat_01", "Stat_02", "Stat_03", "Stat_04", "Stat_05"]

    static var titles: [String] {
        [String(localized: "Fire"), String(localized: "Water"), String(localized: "Thunder"), String(localized: "Ice"), String(localized: "Dragon")]
    }
}

/// The tables of a piece's detail: its skill points and materials (u1704.sql lines 64 and 61,
/// written as JOINs), then the other pieces of its set.
nonisolated enum ArmorDetailSection: CaseIterable, Sendable {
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
                DetailRow(index: index, values: [.text(try row.string("SklTree_Name")), .signedNumber(try row.int("Pt"))],
                          links: [0: Destination(module: .skill, entryID: try row.int("SklTree_ID"))])
            }
        case .materials:
            return try await database.rows("""
                SELECT A.Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, Qty
                FROM DB_ItmtoAmr AS A JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
                WHERE A.Amr_ID = ? ORDER BY A.ID
                """, [SQLValue(armor.id)]).enumerated().map { index, row throws(DatabaseError) in
                let itemID = try row.int("Itm_ID")
                return DetailRow(index: index, values: [.icon(String(format: "Itm_%04d", itemID), try row.string("Itm_Name")), .number(try row.int("Qty"))],
                                 links: [0: Destination(module: .item, entryID: itemID)])
            }
        case .set:
            return set.enumerated().map { index, piece in
                DetailRow(
                    index: index,
                    values: [.icon(piece.iconName, piece.name), .number(piece.defense), .number(piece.maxDefense), .dashedNumber(piece.slots)],
                    // The shown piece is in the table for the totals' sake, but doesn't link.
                    links: piece.id == armor.id ? [:] : [0: Destination(module: .armor, entryID: piece.id)],
                    styles: piece.id == armor.id ? [0: TableCellStyle(isBold: true)] : [:]
                )
            }
        }
    }
}
