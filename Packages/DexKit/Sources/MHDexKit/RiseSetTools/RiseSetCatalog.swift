//
//  RiseSetCatalog.swift
//  MHDexKit
//
//  Created by Leon Li on 2026/12/24.
//

import DexAppKit
import Foundation

/// Lightweight Rise / Sunbreak armor piece record loaded from `DB_Amr` for Set Tools.
public struct RiseSetArmor: RowDecodable, Identifiable, Hashable, Sendable {
    public let id: Int
    public let name: String
    public let part: ArmorPart
    /// `MorF`: 1 male, 2 female, 3 both.
    public let genderRestriction: Int
    /// `Rank`: 1 Low, 2 High, 3 Master.
    public let rankID: Int
    public let rankName: String
    public let rarity: Int
    public let slotLevels: SlotLevels
    public let defense: Int
    public let maxDefense: Int
    /// Fire, water, thunder, ice, and dragon, in column order.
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
        genderRestriction = try row.int("MorF")
        rankID = try row.int("Rank")
        rankName = try row.string("Rank_Name")
        rarity = try row.int("Rare")
        slotLevels = SlotLevels(try row.int("Slot1"), try row.int("Slot2"), try row.int("Slot3"))
        defense = try row.int("Def")
        maxDefense = try row.int("MaxDef")
        resistances = try ["Res_Fire", "Res_Water", "Res_Thunder", "Res_Ice", "Res_Dragon"].map { column throws(DatabaseError) in
            try row.int(column)
        }
        price = try row.int("Price")
    }
}

/// Queries for `RiseSetArmor` from `DB_Amr`.
public enum RiseSetArmorQueries {
    public static func all(
        in database: Database,
        language: GameLanguage,
        hasRankColumn: Bool
    ) async throws(DatabaseError) -> [RiseSetArmor] {
        var armor = try await database.fetch(
            RiseSetArmor.self,
            select(language, hasRankColumn: hasRankColumn) + " WHERE A.Amr_ID > 0 ORDER BY A.Amr_ID"
        )
        var trees: [Int : Set<Int>] = [:]
        for row in try await database.rows("SELECT Amr_ID, SklTree_ID FROM DB_SklTreetoAmr WHERE Amr_ID > 0") {
            trees[try row.int("Amr_ID"), default: []].insert(try row.int("SklTree_ID"))
        }
        for index in armor.indices {
            armor[index].skillTreeIDs = trees[armor[index].id] ?? []
        }
        return armor
    }

    public static func find(
        _ id: Int,
        in database: Database,
        language: GameLanguage,
        hasRankColumn: Bool
    ) async throws(DatabaseError) -> RiseSetArmor? {
        try await database.fetchFirst(
            RiseSetArmor.self,
            select(language, hasRankColumn: hasRankColumn) + " WHERE A.Amr_ID = ?",
            [SQLValue(id)]
        )
    }

    private static func select(_ language: GameLanguage, hasRankColumn: Bool) -> String {
        if hasRankColumn {
            return """
            SELECT A.Amr_ID, B.\(language.column("Amr_Name_")) AS Amr_Name, A.Part, A.MorF, A.Rank,
                   R.\(language.column("Rank_")) AS Rank_Name, A.Rare,
                   A.Slot1, A.Slot2, A.Slot3, A.Def, A.MaxDef,
                   A.Res_Fire, A.Res_Water, A.Res_Thunder, A.Res_Ice, A.Res_Dragon, A.Price
            FROM DB_Amr AS A
            JOIN ID_Amr_Name AS B ON A.Amr_ID = B.Amr_ID
            JOIN ID_Rank AS R ON A.Rank = R.Rank_ID
            """
        } else {
            let rankExpr = "CASE WHEN A.Rare <= 3 THEN 1 ELSE 2 END"
            return """
            SELECT A.Amr_ID, B.\(language.column("Amr_Name_")) AS Amr_Name, A.Part, A.MorF,
                   (\(rankExpr)) AS Rank, R.\(language.column("Rank_")) AS Rank_Name, A.Rare,
                   A.Slot1, A.Slot2, A.Slot3, A.Def, A.MaxDef,
                   A.Res_Fire, A.Res_Water, A.Res_Thunder, A.Res_Ice, A.Res_Dragon, A.Price
            FROM DB_Amr AS A
            JOIN ID_Amr_Name AS B ON A.Amr_ID = B.Amr_ID
            JOIN ID_Rank AS R ON (\(rankExpr)) = R.Rank_ID
            """
        }
    }
}

/// Lightweight Rise / Sunbreak decoration record loaded from `DB_Dco` for Set Tools.
public struct RiseSetDecoration: RowDecodable, Identifiable, Hashable, Sendable {
    public let id: Int
    public let name: String
    public let icon: Int
    public let color: Int
    public let slot: Int
    public let price: Int
    public let skillTreeID: Int
    public let skillTreeName: String
    public let skillTreeColor: Int
    public let skillLevel: Int

    public var iconName: String {
        String(format: "Itm_%03d_%02d", icon, color)
    }

    public var skillIconName: String {
        String(format: "SklTree_%02d", skillTreeColor)
    }

    public var slotText: String {
        "Lv\(slot)"
    }

    public init(row: Row) throws(DatabaseError) {
        id = try row.int("Dco_ID")
        name = try row.string("Dco_Name")
        icon = try row.int("Icon")
        color = try row.int("Color")
        slot = try row.int("Slot")
        price = try row.int("Price")
        skillTreeID = try row.int("SklTree1_ID")
        skillTreeName = try row.string("SklTree_Name")
        skillTreeColor = try row.int("SklTree_Color")
        skillLevel = try row.int("SklTree1_Pt")
    }
}

/// Queries for `RiseSetDecoration` from `DB_Dco`.
public enum RiseSetDecorationQueries {
    public static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [RiseSetDecoration] {
        try await database.fetch(RiseSetDecoration.self, """
            SELECT A.Dco_ID, N.\(language.column("Dco_Name_")) AS Dco_Name, A.Icon, A.Color, A.Slot, A.Price,
                   A.SklTree1_ID, SN.\(language.column("SklTree_Name_")) AS SklTree_Name,
                   ST.Color AS SklTree_Color, A.SklTree1_Pt
            FROM DB_Dco AS A
            JOIN ID_Dco_Name AS N ON A.Dco_ID = N.Dco_ID
            JOIN DB_SklTree AS ST ON A.SklTree1_ID = ST.SklTree_ID
            JOIN ID_SklTree_Name AS SN ON A.SklTree1_ID = SN.SklTree_ID
            ORDER BY A.Dco_ID
            """)
    }
}

/// Lightweight Sunbreak Rampage decoration record loaded from `DB_RampDco` for Set Tools.
public struct RiseSetRampageDecoration: RowDecodable, Identifiable, Hashable, Sendable {
    public let id: Int
    public let name: String
    public let slot: Int
    public let color: Int
    public let price: Int
    public let rampageSkillID: Int
    public let rampageSkillName: String
    public let rampageSkillColor: Int
    public let rampageSkillDescription: String

    public var iconName: String {
        String(format: "RampDco_%d_%02d", slot, color)
    }

    public var skillIconName: String {
        String(format: "RampSkl_%02d", rampageSkillColor)
    }

    public var slotText: String {
        "Lv\(slot)"
    }

    public init(row: Row) throws(DatabaseError) {
        id = try row.int("RampDco_ID")
        name = try row.string("RampDco_Name")
        slot = try row.int("Slot")
        color = try row.int("Color")
        price = try row.int("Price")
        rampageSkillID = try row.int("RampSkl_ID")
        rampageSkillName = try row.string("RampSkl_Name")
        rampageSkillColor = try row.int("RampSkl_Color")
        rampageSkillDescription = try row.string("RampSkl_Des")
    }
}

/// Queries for `RiseSetRampageDecoration` from `DB_RampDco`.
public enum RiseSetRampageDecorationQueries {
    public static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [RiseSetRampageDecoration] {
        try await database.fetch(RiseSetRampageDecoration.self, """
            SELECT A.RampDco_ID, N.\(language.column("RampDco_Name_")) AS RampDco_Name,
                   A.Slot, A.Color, A.Price, A.RampSkl_ID,
                   SN.\(language.column("RampSkl_Name_")) AS RampSkl_Name,
                   RS.Color AS RampSkl_Color,
                   SD.\(language.column("RampSkl_Des_")) AS RampSkl_Des
            FROM DB_RampDco AS A
            JOIN ID_RampDco_Name AS N ON A.RampDco_ID = N.RampDco_ID
            JOIN DB_RampSkl AS RS ON A.RampSkl_ID = RS.RampSkl_ID
            JOIN ID_RampSkl_Name AS SN ON A.RampSkl_ID = SN.RampSkl_ID
            JOIN ID_RampSkl_Des AS SD ON A.RampSkl_ID = SD.RampSkl_ID
            ORDER BY A.RampDco_ID
            """)
    }
}


/// Lightweight level-based skill tree loaded from `DB_SklTree` and `DB_Skl` for Rise / Sunbreak Set Tools.
public struct RiseSetSkillTree: Hashable, Sendable {
    public struct Level: Hashable, Sendable {
        public let id: Int
        public let level: Int
        public let description: String
    }

    public let id: Int
    public let name: String
    public let description: String
    public let maxLevel: Int
    public let color: Int
    public let levels: [Level]

    public var iconName: String {
        String(format: "SklTree_%02d", color)
    }
}

/// Queries for `RiseSetSkillTree` from `DB_SklTree` and `DB_Skl`.
public enum RiseSetSkillTreeQueries {
    public static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [RiseSetSkillTree] {
        let rows = try await database.rows("""
            SELECT T.SklTree_ID, TN.\(language.column("SklTree_Name_")) AS SklTree_Name,
                   TD.\(language.column("SklTree_Des_")) AS SklTree_Des, T.MaxLv, T.Color,
                   S.Skl_ID, S.Pt, SD.\(language.column("Skl_Des_")) AS Skl_Des
            FROM DB_SklTree AS T
            JOIN ID_SklTree_Name AS TN ON T.SklTree_ID = TN.SklTree_ID
            JOIN ID_SklTree_Des AS TD ON T.SklTree_ID = TD.SklTree_ID
            JOIN DB_Skl AS S ON T.SklTree_ID = S.SklTree_ID AND S.Valid = 1
            JOIN ID_Skl_Des AS SD ON S.Skl_ID = SD.Skl_ID
            ORDER BY T.SklTree_ID, S.Pt
            """)
        var order: [Int] = []
        var meta: [Int : (name: String, description: String, maxLevel: Int, color: Int)] = [:]
        var levelsByTree: [Int : [RiseSetSkillTree.Level]] = [:]

        for row in rows {
            let treeID = try row.int("SklTree_ID")
            if meta[treeID] == nil {
                order.append(treeID)
                meta[treeID] = (
                    try row.string("SklTree_Name"),
                    try row.string("SklTree_Des"),
                    try row.int("MaxLv"),
                    try row.int("Color")
                )
            }
            levelsByTree[treeID, default: []].append(RiseSetSkillTree.Level(
                id: try row.int("Skl_ID"),
                level: try row.int("Pt"),
                description: try row.string("Skl_Des")
            ))
        }

        return order.compactMap { treeID in
            guard let info = meta[treeID] else { return nil }
            return RiseSetSkillTree(
                id: treeID,
                name: info.name,
                description: info.description,
                maxLevel: info.maxLevel,
                color: info.color,
                levels: levelsByTree[treeID] ?? []
            )
        }
    }
}
