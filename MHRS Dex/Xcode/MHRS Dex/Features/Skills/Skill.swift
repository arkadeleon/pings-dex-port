//
//  Skill.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation
import MHDexKit

/// A level-based skill tree from `DB_SklTree` and its per-level effects from `DB_Skl`.
struct SkillTree: Hashable, Sendable {
    struct Level: Hashable, Sendable {
        let id: Int
        let level: Int
        let description: String
    }

    let id: Int
    let name: String
    let description: String
    let maxLevel: Int
    let color: Int
    let levels: [Level]

    var iconName: String {
        String(format: "SklTree_%02d", color)
    }

    func matches(_ search: (String) -> Bool) -> Bool {
        search(name) || search(description) || levels.contains { search($0.description) }
    }
}

/// Queries and detail sections for `SkillTree`.
enum SkillTreeQuery {
    static let sections = [
        DetailSectionSpec(id: "Levels", title: String(localized: "Skill", table: "Dex"), columns: [
            .number("Lv", title: String(localized: "Level"), width: 54),
            .text("Description", title: String(localized: "Description"), width: 320),
        ], autosaveName: "SkillDetail.levels"),
        DetailSectionSpec(id: "Decorations", title: String(localized: "Jewel", table: "Dex"), columns: [
            .name("Decoration", title: String(localized: "Jewel", table: "Dex"), width: 200),
            .number("Lv", title: String(localized: "Level"), width: 54),
            .text("Slot", title: String(localized: "Slot", table: "Dex"), width: 54),
        ], autosaveName: "SkillDetail.decorations"),
        DetailSectionSpec(id: "Armor", title: String(localized: "Armor", table: "Dex"), columns: [
            .name("Armor", title: String(localized: "Armor", table: "Dex"), width: 200),
            .number("Lv", title: String(localized: "Level"), width: 54),
            .text("Slot", title: String(localized: "Slot", table: "Dex"), width: 72),
            .number("Def", title: String(localized: "Defense", table: "Dex"), width: 54),
        ], autosaveName: "SkillDetail.armor"),
    ]

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [SkillTree] {
        let rows = try await database.rows(select(language) + " ORDER BY T.SklTree_ID, S.Pt")
        return try buildTrees(from: rows)
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> SkillTree? {
        let rows = try await database.rows(select(language) + " WHERE T.SklTree_ID = ? ORDER BY S.Pt", [SQLValue(id)])
        return try buildTrees(from: rows).first
    }

    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let tree = try await find(id, in: database, language: language) else { return nil }
        var detail = EntryDetail(iconName: tree.iconName, title: tree.name, text: tree.description)
        detail.badges = ["\(String(localized: "Max Level")) \(tree.maxLevel)"]
        detail.rows["Levels"] = tree.levels.enumerated().map { index, level in
            DetailRow(index: index, values: [.number(level.level), .text(level.description)])
        }
        detail.rows["Decorations"] = try await database.rows("""
            SELECT A.Dco_ID, A.Pt, D.Icon, D.Color, D.Slot, N.\(language.column("Dco_Name_")) AS Dco_Name
            FROM DB_SklTreetoDco AS A
            JOIN DB_Dco AS D ON A.Dco_ID = D.Dco_ID
            JOIN ID_Dco_Name AS N ON A.Dco_ID = N.Dco_ID
            WHERE A.SklTree_ID = ? AND D.Valid = 1
            ORDER BY D.Slot, A.Dco_ID
            """, [SQLValue(id)]).enumerated().map { index, row throws(DatabaseError) in
            let dcoID = try row.int("Dco_ID")
            let icon = String(format: "Itm_%03d_%02d", try row.int("Icon"), try row.int("Color"))
            let slot = try row.int("Slot")
            return DetailRow(
                index: index,
                values: [.icon(icon, try row.string("Dco_Name")), .number(try row.int("Pt")), .text("Lv\(slot)")],
                links: [0 : Destination(module: .decoration, entryID: dcoID)]
            )
        }
        detail.rows["Armor"] = try await database.rows("""
            SELECT A.Amr_ID, A.Pt, B.Part, B.Rare, B.Slot1, B.Slot2, B.Slot3, B.Def,
                   N.\(language.column("Amr_Name_")) AS Amr_Name
            FROM DB_SklTreetoAmr AS A
            JOIN DB_Amr AS B ON A.Amr_ID = B.Amr_ID
            JOIN ID_Amr_Name AS N ON A.Amr_ID = N.Amr_ID
            WHERE A.SklTree_ID = ? AND B.Valid = 1
            ORDER BY A.Pt DESC, B.Def DESC, A.Amr_ID
            """, [SQLValue(id)]).enumerated().map { index, row throws(DatabaseError) in
            let armorID = try row.int("Amr_ID")
            let icon = String(format: "Amr_%02d%02d", try row.int("Part"), try row.int("Rare"))
            let slots = SlotLevels(try row.int("Slot1"), try row.int("Slot2"), try row.int("Slot3"))
            return DetailRow(
                index: index,
                values: [
                    .icon(icon, try row.string("Amr_Name")),
                    .number(try row.int("Pt")),
                    .text(slots.text),
                    .number(try row.int("Def")),
                ],
                links: [0 : Destination(module: .armor, entryID: armorID)]
            )
        }
        return detail
    }

    private static func buildTrees(from rows: [Row]) throws(DatabaseError) -> [SkillTree] {
        var order: [Int] = []
        var meta: [Int : (name: String, description: String, maxLevel: Int, color: Int)] = [:]
        var levelsByTree: [Int : [SkillTree.Level]] = [:]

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
            levelsByTree[treeID, default: []].append(SkillTree.Level(
                id: try row.int("Skl_ID"),
                level: try row.int("Pt"),
                description: try row.string("Skl_Des")
            ))
        }

        return order.compactMap { treeID in
            guard let info = meta[treeID] else { return nil }
            return SkillTree(
                id: treeID,
                name: info.name,
                description: info.description,
                maxLevel: info.maxLevel,
                color: info.color,
                levels: levelsByTree[treeID] ?? []
            )
        }
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT T.SklTree_ID, TN.\(language.column("SklTree_Name_")) AS SklTree_Name,
               TD.\(language.column("SklTree_Des_")) AS SklTree_Des, T.MaxLv, T.Color,
               S.Skl_ID, S.Pt, SD.\(language.column("Skl_Des_")) AS Skl_Des
        FROM DB_SklTree AS T
        JOIN ID_SklTree_Name AS TN ON T.SklTree_ID = TN.SklTree_ID
        JOIN ID_SklTree_Des AS TD ON T.SklTree_ID = TD.SklTree_ID
        JOIN DB_Skl AS S ON T.SklTree_ID = S.SklTree_ID AND S.Valid = 1
        JOIN ID_Skl_Des AS SD ON S.Skl_ID = SD.Skl_ID
        """
    }
}
