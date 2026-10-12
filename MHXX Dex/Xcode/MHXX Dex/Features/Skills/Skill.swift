//
//  Skill.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import Foundation

/// A skill tree (`ID_SklTree_Name`) that at least one skill belongs to.
nonisolated struct SkillTree: RowDecodable, Identifiable, Hashable {
    let id: Int
    let name: String

    init(row: Row) throws(DatabaseError) {
        id = try row.int("SklTree_ID")
        name = try row.string("SklTree_Name")
    }

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [SkillTree] {
        try await database.query(select(language) + " WHERE SklTree_ID IN (SELECT SklTree_ID FROM DB_Skl) ORDER BY SklTree_ID")
    }

    static func find(_ id: SkillTree.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> SkillTree? {
        try await database.queryFirst(select(language) + " WHERE SklTree_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        "SELECT SklTree_ID, \(language.column(prefix: "SklTree_Name_")) AS SklTree_Name FROM ID_SklTree_Name"
    }
}

/// A skill activated at a point total in its tree (`DB_Skl`).
nonisolated struct Skill: RowDecodable, Identifiable, Hashable {
    let id: Int
    let name: String
    /// Points needed; negative skills activate at negative totals.
    let points: Int
    let description: String

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Skl_ID")
        name = try row.string("Skl_Name")
        points = try row.int("Pt")
        description = try row.string("Skl_Des")
    }

    /// Mirrors the Windows app's skill query (form `e`), for one tree.
    static func all(in treeID: SkillTree.ID, database: Database, language: GameLanguage) async throws(DatabaseError) -> [Skill] {
        try await database.query("""
            SELECT A.Skl_ID, B.\(language.column(prefix: "Skl_Name_")) AS Skl_Name, Pt,
                   D.\(language.column(prefix: "Skl_Des_")) AS Skl_Des
            FROM DB_Skl AS A
            JOIN ID_Skl_Name AS B ON A.Skl_ID = B.Skl_ID
            JOIN ID_Skl_Des AS D ON A.Skl_ID = D.Skl_ID
            WHERE A.SklTree_ID = ? ORDER BY A.Skl_ID
            """, [SQLValue(treeID)])
    }
}

/// An armor piece that gives points in a skill tree.
nonisolated struct SkillTreeArmor: RowDecodable, Identifiable, Hashable {
    let id: Int
    let armorID: Armor.ID
    let name: String
    let rarity: Int
    let part: Int
    let slots: Int
    let defense: Int
    let points: Int

    var iconName: String {
        String(format: "Amr_%02d%02d", part, rarity)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("ID")
        armorID = try row.int("Amr_ID")
        name = try row.string("Amr_Name")
        rarity = try row.int("Rare")
        part = try row.int("Part")
        slots = try row.int("Slot")
        defense = try row.int("Def")
        points = try row.int("Pt")
    }

    /// Mirrors the Windows app's armor-by-skill-tree query.
    static func all(in treeID: SkillTree.ID, database: Database, language: GameLanguage) async throws(DatabaseError) -> [SkillTreeArmor] {
        try await database.query("""
            SELECT A.ID, A.Amr_ID, C.\(language.column(prefix: "Amr_Name_")) AS Amr_Name, Rare, Part, Slot, Def, Pt
            FROM DB_SklTreetoAmr AS A
            JOIN DB_Amr AS B ON A.Amr_ID = B.Amr_ID
            JOIN ID_Amr_Name AS C ON A.Amr_ID = C.Amr_ID
            WHERE A.SklTree_ID = ? ORDER BY A.ID
            """, [SQLValue(treeID)])
    }
}

/// A decoration that gives points in a skill tree.
nonisolated struct SkillTreeJewel: RowDecodable, Identifiable, Hashable {
    let id: Int
    let jewelID: Int
    /// Decorations are items; their pages live in the item list until the jewel screen exists.
    let itemID: Item.ID
    let name: String
    let slots: Int
    let points: Int

    var iconName: String {
        String(format: "Itm_%04d", itemID)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("ID")
        jewelID = try row.int("Jew_ID")
        itemID = try row.int("Itm_ID")
        name = try row.string("Jew_Name")
        slots = try row.int("Slot")
        points = try row.int("Pt")
    }

    /// Mirrors the Windows app's jewel-by-skill-tree query.
    static func all(in treeID: SkillTree.ID, database: Database, language: GameLanguage) async throws(DatabaseError) -> [SkillTreeJewel] {
        try await database.query("""
            SELECT A.ID, A.Jew_ID, C.Itm_ID, B.\(language.column(prefix: "Itm_Name_")) AS Jew_Name, Slot, Pt
            FROM DB_SklTreetoJew AS A
            JOIN DB_Jew AS C ON A.Jew_ID = C.Jew_ID
            JOIN ID_Itm_Name AS B ON C.Itm_ID = B.Itm_ID
            WHERE A.SklTree_ID = ? ORDER BY A.ID
            """, [SQLValue(treeID)])
    }
}
