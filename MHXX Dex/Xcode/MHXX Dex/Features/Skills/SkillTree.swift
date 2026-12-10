//
//  SkillTree.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import DexAppKit
import Foundation

/// A skill tree and its skills, from form `e`'s skill query: `DB_Skl` with the skill, tree
/// and description names, in `Skl_ID` order (the query has no `ORDER BY`).
nonisolated struct SkillTree: Hashable, Sendable {
    struct Skill: Hashable, Sendable {
        let id: Int
        let name: String
        /// The points that activate it; negative for a bad skill.
        let points: Int
        let description: String
    }

    let id: Int
    let name: String
    let skills: [Skill]

    /// "Negate Poison, Poison", the tree's skills for the list.
    var skillNames: String {
        skills.map(\.name).joined(separator: ", ")
    }

    /// Whether the list's search matches, as form `e`'s `Skl_Name`, `SklTree_Name` or `Skl_Des`
    /// `LIKE` does: the tree's name, or any of its skills' names or descriptions.
    func matches(_ search: (String) -> Bool) -> Bool {
        search(name) || skills.contains { search($0.name) || search($0.description) }
    }

    /// Every tree that has skills, in ID order.
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [SkillTree] {
        try await trees(database.rows(select(language) + " ORDER BY A.Skl_ID"))
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> SkillTree? {
        try await trees(database.rows(select(language) + " WHERE A.SklTree_ID = ? ORDER BY A.Skl_ID", [SQLValue(id)])).first
    }

    private static func trees(_ rows: [Row]) throws(DatabaseError) -> [SkillTree] {
        var skills: [Int: [Skill]] = [:]
        var names: [Int: String] = [:]
        for row in rows {
            let treeID = try row.int("SklTree_ID")
            names[treeID] = try row.string("SklTree_Name")
            skills[treeID, default: []].append(Skill(
                id: try row.int("Skl_ID"), name: try row.string("Skl_Name"), points: try row.int("Pt"), description: try row.string("Skl_Des")
            ))
        }
        return skills.keys.sorted().map { SkillTree(id: $0, name: names[$0] ?? "", skills: skills[$0] ?? []) }
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.Skl_ID, B.\(language.column("Skl_Name_")) AS Skl_Name, A.SklTree_ID, C.\(language.column("SklTree_Name_")) AS SklTree_Name,
               Pt, D.\(language.column("Skl_Des_")) AS Skl_Des
        FROM DB_Skl AS A
        JOIN ID_Skl_Name AS B ON A.Skl_ID = B.Skl_ID
        JOIN ID_SklTree_Name AS C ON A.SklTree_ID = C.SklTree_ID
        JOIN ID_Skl_Des AS D ON A.Skl_ID = D.Skl_ID
        """
    }

    // MARK: Detail

    /// The detail's tables: the tree's skills, then the decorations and armor with points in it
    /// (form `e`'s by-tree queries, u1704.sql lines 49 and 46, written as JOINs).
    static let sections = [
        DetailSectionSpec(id: "Skills", title: String(localized: "Skill", table: "Dex"), columns: [
            .name("Skill", title: String(localized: "Skill", table: "Dex"), width: 150),
            .number("Pt", title: String(localized: "Point", table: "Dex")),
            .text("Description", title: String(localized: "Description", table: "Dex"), width: 260),
        ], autosaveName: "SkillDetail.skills"),
        DetailSectionSpec(id: "Decorations", title: String(localized: "Jewel", table: "Dex"), columns: [
            .name("Decoration", title: String(localized: "Jewel", table: "Dex"), width: 180),
            .number("Pt", title: String(localized: "Point", table: "Dex")),
            .number("Slot", title: String(localized: "Slot", table: "Dex")),
        ], autosaveName: "SkillDetail.decorations"),
        DetailSectionSpec(id: "Armor", title: String(localized: "Armor", table: "Dex"), columns: [
            .name("Armor", title: String(localized: "Armor", table: "Dex"), width: 180),
            .number("Pt", title: String(localized: "Point", table: "Dex")),
            .number("Slot", title: String(localized: "Slot", table: "Dex")),
            .number("Def", title: String(localized: "Defense", table: "Dex")),
        ], autosaveName: "SkillDetail.armor"),
    ]

    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let tree = try await find(id, in: database, language: language) else { return nil }
        var detail = EntryDetail(title: tree.name)
        detail.rows["Skills"] = tree.skills.enumerated().map { index, skill in
            DetailRow(index: index, values: [.text(skill.name), .signedNumber(skill.points), .text(skill.description)])
        }
        detail.rows["Decorations"] = try await database.rows("""
            SELECT Pt, A.Jew_ID, C.Itm_ID, B.\(language.column("Itm_Name_")) AS Jew_Name, Slot, \(Decoration.recipeColumns("C"))
            FROM DB_SklTreetoJew AS A
            JOIN DB_Jew AS C ON A.Jew_ID = C.Jew_ID
            JOIN ID_Itm_Name AS B ON C.Itm_ID = B.Itm_ID
            WHERE A.SklTree_ID = ? ORDER BY A.ID
            """, [SQLValue(id)]).enumerated().map { index, row throws(DatabaseError) in
            DetailRow(
                index: index,
                values: [
                    .icon(String(format: "Itm_%04d", try row.int("Itm_ID")), Decoration.displayName(try row.string("Jew_Name"), recipe: try Decoration.recipe(in: row))),
                    .signedNumber(try row.int("Pt")), .dashedNumber(try row.int("Slot")),
                ],
                links: [0: Destination(module: .decoration, entryID: try row.int("Jew_ID"))]
            )
        }
        detail.rows["Armor"] = try await database.rows("""
            SELECT Pt, A.Amr_ID, Rare, Part, C.\(language.column("Amr_Name_")) AS Amr_Name, Slot, Def
            FROM DB_SklTreetoAmr AS A
            JOIN DB_Amr AS B ON A.Amr_ID = B.Amr_ID
            JOIN ID_Amr_Name AS C ON A.Amr_ID = C.Amr_ID
            WHERE A.SklTree_ID = ? ORDER BY A.ID
            """, [SQLValue(id)]).enumerated().map { index, row throws(DatabaseError) in
            DetailRow(
                index: index,
                values: [
                    .icon(String(format: "Amr_%02d%02d", try row.int("Part"), try row.int("Rare")), try row.string("Amr_Name")),
                    .signedNumber(try row.int("Pt")), .dashedNumber(try row.int("Slot")), .number(try row.int("Def")),
                ],
                links: [0: Destination(module: .armor, entryID: try row.int("Amr_ID"))]
            )
        }
        return detail
    }
}
