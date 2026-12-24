//
//  MHSetCatalog.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation

/// Lightweight armor piece record loaded from `DB_Amr` for Set Tools.
public struct MHSetArmor: RowDecodable, Identifiable, Hashable, Sendable {
    public let id: Int
    public let name: String
    public let part: ArmorPart
    /// `BorG`: 0 both, 1 blademaster, 2 gunner.
    public let classRestriction: Int
    /// `MorF`: 0 both, 1 male, 2 female.
    public let genderRestriction: Int
    public let rarity: Int
    public let slots: Int
    public let defense: Int
    public let maxDefense: Int
    /// Fire, water, thunder, ice and dragon, in column order.
    public let resistances: [Int]
    public let price: Int
    public var skillTreeIDs: Set<Int> = []

    public var iconName: String {
        String(format: "Amr_%02d%02d", part.rawValue, rarity)
    }

    public init(row: Row) throws(DatabaseError) {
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
    }
}

/// Queries for `SetArmor` from `DB_Amr`.
public enum MHSetArmorQueries {
    public static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [MHSetArmor] {
        var armor = try await database.fetch(MHSetArmor.self, select(language) + " WHERE A.Amr_ID > 0 ORDER BY A.Amr_ID")
        var trees: [Int : Set<Int>] = [:]
        for row in try await database.rows("SELECT Amr_ID, SklTree_ID FROM DB_SklTreetoAmr WHERE Amr_ID > 0") {
            trees[try row.int("Amr_ID"), default: []].insert(try row.int("SklTree_ID"))
        }
        for index in armor.indices {
            armor[index].skillTreeIDs = trees[armor[index].id] ?? []
        }
        return armor
    }

    public static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> MHSetArmor? {
        try await database.fetchFirst(MHSetArmor.self, select(language) + " WHERE A.Amr_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.Amr_ID, B.\(language.column("Amr_Name_")) AS Amr_Name, BorG, MorF, Rare, Part, Slot, Def, MaxDef,
               Res_Fire, Res_Water, Res_Thunder, Res_Ice, Res_Dragon, Price
        FROM DB_Amr AS A JOIN ID_Amr_Name AS B ON A.Amr_ID = B.Amr_ID
        """
    }
}

/// Lightweight decoration recipe record loaded from `DB_Jew` for Set Tools.
public struct MHSetDecoration: RowDecodable, Identifiable, Hashable, Sendable {
    public struct SkillPoints: Hashable, Sendable {
        public let treeID: Int
        public let treeName: String
        public let points: Int
    }

    public let id: Int
    public let itemID: Int
    public let name: String
    public let slots: Int
    public let price: Int
    public let skills: [SkillPoints]
    public var recipe: Int?

    public var iconName: String {
        String(format: "Itm_%04d", itemID)
    }

    public var displayName: String {
        recipe.map { String(localized: "\(name) (Recipe \($0))", bundle: .module) } ?? name
    }

    public init(row: Row) throws(DatabaseError) {
        id = try row.int("Jew_ID")
        itemID = try row.int("Itm_ID")
        name = try row.string("Jew_Name")
        slots = try row.int("Slot")
        price = try row.int("Price")
        var skills: [SkillPoints] = []
        for n in 1...2 where try row.int("SklTree\(n)_ID") > 0 {
            skills.append(SkillPoints(
                treeID: try row.int("SklTree\(n)_ID"),
                treeName: try row.string("SklTree\(n)_Name"),
                points: try row.int("SklTree\(n)_Pt")
            ))
        }
        self.skills = skills
    }
}

/// Queries for `SetDecoration` from `DB_Jew`.
public enum MHSetDecorationQueries {
    public static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [MHSetDecoration] {
        let rows = try await database.fetch(MHSetDecoration.self, select(language) + " ORDER BY A.Jew_ID")
        let counts = Dictionary(grouping: rows, by: \.itemID).mapValues(\.count)
        var seen: [Int : Int] = [:]
        return rows.map { decoration in
            var decoration = decoration
            if counts[decoration.itemID, default: 0] > 1 {
                seen[decoration.itemID, default: 0] += 1
                decoration.recipe = seen[decoration.itemID]
            }
            return decoration
        }
    }

    private static func select(_ language: GameLanguage) -> String {
        let tree = language.column("SklTree_Name_")
        return """
            SELECT A.Jew_ID, A.Itm_ID, B.\(language.column("Itm_Name_")) AS Jew_Name, Slot, Price,
                   SklTree1_ID, C.\(tree) AS SklTree1_Name, SklTree1_Pt,
                   SklTree2_ID, D.\(tree) AS SklTree2_Name, SklTree2_Pt
            FROM DB_Jew AS A
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            JOIN ID_SklTree_Name AS C ON A.SklTree1_ID = C.SklTree_ID
            JOIN ID_SklTree_Name AS D ON A.SklTree2_ID = D.SklTree_ID
            """
    }
}

/// Lightweight skill tree and activation thresholds loaded from `DB_Skl` for Set Tools.
public struct MHSetSkillTree: Hashable, Sendable {
    public struct Skill: Hashable, Sendable {
        public let id: Int
        public let name: String
        public let points: Int
    }

    public let id: Int
    public let name: String
    public let skills: [Skill]
}

/// Queries for `SetSkillTree` from `DB_Skl`.
public enum MHSetSkillTreeQueries {
    public static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [MHSetSkillTree] {
        let rows = try await database.rows("""
            SELECT A.Skl_ID, B.\(language.column("Skl_Name_")) AS Skl_Name, A.SklTree_ID,
                   C.\(language.column("SklTree_Name_")) AS SklTree_Name, Pt
            FROM DB_Skl AS A
            JOIN ID_Skl_Name AS B ON A.Skl_ID = B.Skl_ID
            JOIN ID_SklTree_Name AS C ON A.SklTree_ID = C.SklTree_ID
            ORDER BY A.Skl_ID
            """)
        var skills: [Int : [MHSetSkillTree.Skill]] = [:]
        var names: [Int : String] = [:]
        for row in rows {
            let treeID = try row.int("SklTree_ID")
            names[treeID] = try row.string("SklTree_Name")
            skills[treeID, default: []].append(MHSetSkillTree.Skill(
                id: try row.int("Skl_ID"),
                name: try row.string("Skl_Name"),
                points: try row.int("Pt")
            ))
        }
        return skills.keys.sorted().map { MHSetSkillTree(id: $0, name: names[$0] ?? "", skills: skills[$0] ?? []) }
    }
}
