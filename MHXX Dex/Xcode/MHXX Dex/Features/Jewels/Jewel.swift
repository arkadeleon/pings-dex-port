//
//  Jewel.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import Foundation

/// A decoration recipe from `DB_Jew`.
///
/// Some decorations have two recipes; each is its own `Jew_ID` for the same item.
nonisolated struct Jewel: RowDecodable, Identifiable, Hashable {
    /// Points in one skill tree.
    struct SkillPoints: Hashable, Sendable {
        let treeID: SkillTree.ID
        let tree: String
        let points: Int
    }

    let id: Int
    let itemID: Item.ID
    let name: String
    let slots: Int
    let price: Int
    let skills: [SkillPoints]

    var iconName: String {
        String(format: "Itm_%04d", itemID)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Jew_ID")
        itemID = try row.int("Itm_ID")
        name = try row.string("Jew_Name")
        slots = try row.int("Slot")
        price = try row.int("Price")
        var skills: [SkillPoints] = []
        for n in 1...2 {
            let treeID = try row.int("SklTree\(n)_ID")
            if treeID > 0 {
                skills.append(SkillPoints(
                    treeID: treeID,
                    tree: try row.string("SklTree\(n)_Name"),
                    points: try row.int("SklTree\(n)_Pt")
                ))
            }
        }
        self.skills = skills
    }

    /// Mirrors the Windows app's decoration list query (form `j`).
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Jewel] {
        try await database.query(select(language) + " ORDER BY A.Jew_ID")
    }

    static func find(_ id: Jewel.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Jewel? {
        try await database.queryFirst(select(language) + " WHERE A.Jew_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        let tree = language.column(prefix: "SklTree_Name_")
        return """
            SELECT A.Jew_ID, A.Itm_ID, B.\(language.column(prefix: "Itm_Name_")) AS Jew_Name, Slot, Price,
                   SklTree1_ID, C.\(tree) AS SklTree1_Name, SklTree1_Pt, SklTree2_ID, D.\(tree) AS SklTree2_Name, SklTree2_Pt
            FROM DB_Jew AS A
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            JOIN ID_SklTree_Name AS C ON A.SklTree1_ID = C.SklTree_ID
            JOIN ID_SklTree_Name AS D ON A.SklTree2_ID = D.SklTree_ID
            """
    }

    /// For decorations with several recipes, which one this is (1-based), keyed by jewel ID.
    static func recipeNumbers(_ jewels: [Jewel]) -> [Jewel.ID: Int] {
        let byItem = Dictionary(grouping: jewels, by: \.itemID)
        var numbers: [Jewel.ID: Int] = [:]
        for recipes in byItem.values where recipes.count > 1 {
            for (index, jewel) in recipes.sorted(by: { $0.id < $1.id }).enumerated() {
                numbers[jewel.id] = index + 1
            }
        }
        return numbers
    }
}

/// One crafting material for a decoration recipe (`DB_ItmtoJew`).
nonisolated struct JewelMaterial: RowDecodable, Identifiable, Hashable {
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

    /// Mirrors the Windows app's per-decoration material query.
    static func all(for jewelID: Jewel.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [JewelMaterial] {
        try await database.query("""
            SELECT A.ID, A.Itm_ID, B.\(language.column(prefix: "Itm_Name_")) AS Itm_Name, Qty
            FROM DB_ItmtoJew AS A JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.Jew_ID = ? ORDER BY A.ID
            """, [SQLValue(jewelID)])
    }
}
