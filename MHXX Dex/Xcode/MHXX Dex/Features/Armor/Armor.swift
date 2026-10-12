//
//  Armor.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import Foundation

/// An armor slot, numbered like `DB_Amr.Part`.
nonisolated enum ArmorPart: Int, CaseIterable, Identifiable, Hashable, Sendable {
    case head = 1
    case chest
    case arms
    case waist
    case legs

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .head: "Head"
        case .chest: "Chest"
        case .arms: "Arms"
        case .waist: "Waist"
        case .legs: "Legs"
        }
    }
}

/// Who can wear a piece: `DB_Amr.BorG` (0 both, 1 blademaster, 2 gunner).
nonisolated enum HunterClass: Int, CaseIterable, Identifiable, Hashable, Sendable {
    case both = 0
    case blademaster
    case gunner

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .both: "Both"
        case .blademaster: "Blademaster"
        case .gunner: "Gunner"
        }
    }
}

/// `DB_Amr.MorF` (0 both, 1 male, 2 female).
nonisolated enum ArmorGender: Int, CaseIterable, Identifiable, Hashable, Sendable {
    case both = 0
    case male
    case female

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .both: "Both"
        case .male: "Male"
        case .female: "Female"
        }
    }
}

/// An armor piece from `DB_Amr`.
nonisolated struct Armor: RowDecodable, Identifiable, Hashable {
    let id: Int
    let name: String
    let hunterClass: HunterClass
    let gender: ArmorGender
    let rarity: Int
    let part: ArmorPart
    let slots: Int
    let defense: Int
    let maximumDefense: Int
    let price: Int
    /// Fire, water, thunder, ice and dragon, matching `Stat_01`…`Stat_05`.
    let resistances: [Int]
    /// The set's preview image name (`AmrImg_nnnn`), shared by every piece of a set.
    let setImage: String

    var iconName: String {
        String(format: "Amr_%02d%02d", part.rawValue, rarity)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Amr_ID")
        name = try row.string("Amr_Name")
        hunterClass = HunterClass(rawValue: try row.int("BorG")) ?? .both
        gender = ArmorGender(rawValue: try row.int("MorF")) ?? .both
        rarity = try row.int("Rare")
        part = ArmorPart(rawValue: try row.int("Part")) ?? .head
        slots = try row.int("Slot")
        defense = try row.int("Def")
        maximumDefense = try row.int("MaxDef")
        price = try row.int("Price")
        resistances = [
            try row.int("Res_Fire"), try row.int("Res_Water"), try row.int("Res_Thunder"),
            try row.int("Res_Ice"), try row.int("Res_Dragon"),
        ]
        setImage = try row.string("Amr_ImgFile")
    }

    /// Mirrors the Windows app's armor list query (form `q`), unfiltered.
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Armor] {
        try await database.query(select(language) + " WHERE A.Amr_ID > 0 ORDER BY A.Amr_ID")
    }

    static func find(_ id: Armor.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Armor? {
        try await database.queryFirst(select(language) + " WHERE A.Amr_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.Amr_ID, B.\(language.column(prefix: "Amr_Name_")) AS Amr_Name, BorG, MorF, Rare, Part, Slot, Def, MaxDef,
               Res_Fire, Res_Water, Res_Thunder, Res_Ice, Res_Dragon, Price, Amr_ImgFile
        FROM DB_Amr AS A JOIN ID_Amr_Name AS B ON A.Amr_ID = B.Amr_ID
        """
    }
}

/// Consecutive pieces that share a preview image form one set.
nonisolated struct ArmorSet: Identifiable, Hashable, Sendable {
    let pieces: [Armor]

    var id: Armor.ID { pieces[0].id }

    static func group(_ pieces: [Armor]) -> [ArmorSet] {
        var sets: [[Armor]] = []
        for piece in pieces {
            if let last = sets.last?.last, last.setImage == piece.setImage {
                sets[sets.count - 1].append(piece)
            } else {
                sets.append([piece])
            }
        }
        return sets.map(ArmorSet.init)
    }
}

/// Skill points a piece gives (`DB_SklTreetoAmr`).
nonisolated struct ArmorSkillPoints: RowDecodable, Identifiable, Hashable {
    let id: Int
    let skillTreeID: Int
    let skillTree: String
    let points: Int

    init(row: Row) throws(DatabaseError) {
        id = try row.int("ID")
        skillTreeID = try row.int("SklTree_ID")
        skillTree = try row.string("SklTree_Name")
        points = try row.int("Pt")
    }

    /// Mirrors the Windows app's per-piece skill query.
    static func all(for armorID: Armor.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [ArmorSkillPoints] {
        try await database.query("""
            SELECT A.ID, A.SklTree_ID, B.\(language.column(prefix: "SklTree_Name_")) AS SklTree_Name, Pt
            FROM DB_SklTreetoAmr AS A JOIN ID_SklTree_Name AS B ON A.SklTree_ID = B.SklTree_ID
            WHERE A.Amr_ID = ? ORDER BY A.ID
            """, [SQLValue(armorID)])
    }
}

/// One crafting material (`DB_ItmtoAmr`).
nonisolated struct ArmorMaterial: RowDecodable, Identifiable, Hashable {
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

    /// Mirrors the Windows app's per-piece material query.
    static func all(for armorID: Armor.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [ArmorMaterial] {
        try await database.query("""
            SELECT A.ID, A.Itm_ID, B.\(language.column(prefix: "Itm_Name_")) AS Itm_Name, Qty
            FROM DB_ItmtoAmr AS A JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.Amr_ID = ? ORDER BY A.ID
            """, [SQLValue(armorID)])
    }
}
