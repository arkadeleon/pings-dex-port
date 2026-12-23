//
//  SkillTree.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation

/// A skill tree and its skills from `DB_Skl`.
struct SkillTree: Hashable, Sendable {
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

    /// "Negate Poison, Double Poison", the tree's skills for the list.
    var skillNames: String {
        skills.map(\.name).joined(separator: ", ")
    }

    /// Matches the tree's name, or any of its skills' names or descriptions.
    func matches(_ search: (String) -> Bool) -> Bool {
        search(name) || skills.contains { search($0.name) || search($0.description) }
    }
}

/// Queries and detail builders for `DB_Skl` and `DB_CompSkl`.
enum SkillTreeQueries {
    static let sections = [
        DetailSectionSpec(
            id: "Skills",
            title: String(localized: "Skill", table: "Dex"),
            columns: [
                .name("Skill", title: String(localized: "Skill", table: "Dex"), width: 150),
                .number("Pt", title: String(localized: "Point", table: "Dex")),
                .text("Description", title: String(localized: "Description", table: "Dex"), width: 260),
            ],
            autosaveName: "SkillDetail.skills"
        ),
        DetailSectionSpec(
            id: "CompoundComponents",
            title: String(localized: "Included Skills"),
            columns: [
                .name("Skill", title: String(localized: "Skill", table: "Dex"), width: 150),
                .text("SkillTree", title: String(localized: "SkillTree", table: "Dex"), width: 130),
                .text("Description", title: String(localized: "Description", table: "Dex"), width: 240),
            ],
            autosaveName: "SkillDetail.compoundComponents"
        ),
        DetailSectionSpec(
            id: "CompoundParents",
            title: String(localized: "Included In"),
            columns: [
                .name("CompoundSkill", title: String(localized: "Skill", table: "Dex"), width: 150),
                .text("SkillTree", title: String(localized: "SkillTree", table: "Dex"), width: 130),
                .text("ComponentSkill", title: String(localized: "Included Skill"), width: 150),
            ],
            autosaveName: "SkillDetail.compoundParents"
        ),
        DetailSectionSpec(
            id: "Decorations",
            title: String(localized: "Jewel", table: "Dex"),
            columns: [
                .name("Decoration", title: String(localized: "Jewel", table: "Dex"), width: 180),
                .number("Pt", title: String(localized: "Point", table: "Dex")),
                .number("Slot", title: String(localized: "Slot", table: "Dex")),
            ],
            autosaveName: "SkillDetail.decorations"
        ),
        DetailSectionSpec(
            id: "Armor",
            title: String(localized: "Armor", table: "Dex"),
            columns: [
                .name("Armor", title: String(localized: "Armor", table: "Dex"), width: 180),
                .number("Pt", title: String(localized: "Point", table: "Dex")),
                .number("Slot", title: String(localized: "Slot", table: "Dex")),
                .number("Def", title: String(localized: "Defense", table: "Dex")),
            ],
            autosaveName: "SkillDetail.armor"
        ),
    ]

    /// Every tree that has skills, in ID order.
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [SkillTree] {
        try await trees(database.rows(select(language) + " ORDER BY A.Skl_ID"))
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> SkillTree? {
        try await trees(database.rows(select(language) + " WHERE A.SklTree_ID = ? ORDER BY A.Skl_ID", [SQLValue(id)])).first
    }

    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let tree = try await find(id, in: database, language: language) else { return nil }
        var detail = EntryDetail(title: tree.name)
        detail.rows["Skills"] = tree.skills.enumerated().map { index, skill in
            DetailRow(index: index, values: [.text(skill.name), .signedNumber(skill.points), .text(skill.description)])
        }
        detail.rows["CompoundComponents"] = try await database.rows("""
            SELECT S.SklTree_ID, SN.\(language.column("Skl_Name_")) AS Skl_Name,
                   TN.\(language.column("SklTree_Name_")) AS SklTree_Name,
                   SD.\(language.column("Skl_Des_")) AS Skl_Des
            FROM DB_CompSkl AS C
            JOIN DB_Skl AS Comp ON C.CompSkl_ID = Comp.Skl_ID
            JOIN DB_Skl AS S ON C.Skl_ID = S.Skl_ID
            JOIN ID_Skl_Name AS SN ON S.Skl_ID = SN.Skl_ID
            JOIN ID_SklTree_Name AS TN ON S.SklTree_ID = TN.SklTree_ID
            JOIN ID_Skl_Des AS SD ON S.Skl_ID = SD.Skl_ID
            WHERE Comp.SklTree_ID = ?
            ORDER BY C.CompSkl_ID, C.Skl_ID
            """, [SQLValue(id)]).enumerated().map { index, row throws(DatabaseError) in
            let treeID = try row.int("SklTree_ID")
            return DetailRow(
                index: index,
                values: [.text(try row.string("Skl_Name")), .text(try row.string("SklTree_Name")), .text(try row.string("Skl_Des"))],
                links: [1 : Destination(module: .skill, entryID: treeID)]
            )
        }
        detail.rows["CompoundParents"] = try await database.rows("""
            SELECT Comp.SklTree_ID, CN.\(language.column("Skl_Name_")) AS CompSkl_Name,
                   CTN.\(language.column("SklTree_Name_")) AS CompSklTree_Name,
                   SN.\(language.column("Skl_Name_")) AS Skl_Name
            FROM DB_CompSkl AS C
            JOIN DB_Skl AS S ON C.Skl_ID = S.Skl_ID
            JOIN DB_Skl AS Comp ON C.CompSkl_ID = Comp.Skl_ID
            JOIN ID_Skl_Name AS CN ON Comp.Skl_ID = CN.Skl_ID
            JOIN ID_SklTree_Name AS CTN ON Comp.SklTree_ID = CTN.SklTree_ID
            JOIN ID_Skl_Name AS SN ON S.Skl_ID = SN.Skl_ID
            WHERE S.SklTree_ID = ?
            ORDER BY C.CompSkl_ID, C.Skl_ID
            """, [SQLValue(id)]).enumerated().map { index, row throws(DatabaseError) in
            let treeID = try row.int("SklTree_ID")
            return DetailRow(
                index: index,
                values: [.text(try row.string("CompSkl_Name")), .text(try row.string("CompSklTree_Name")), .text(try row.string("Skl_Name"))],
                links: [1 : Destination(module: .skill, entryID: treeID)]
            )
        }
        detail.rows["Decorations"] = try await database.rows("""
            SELECT Pt, A.Jew_ID, C.Itm_ID, B.\(language.column("Itm_Name_")) AS Jew_Name, Slot, \(DecorationQueries.recipeColumns("C"))
            FROM DB_SklTreetoJew AS A
            JOIN DB_Jew AS C ON A.Jew_ID = C.Jew_ID
            JOIN ID_Itm_Name AS B ON C.Itm_ID = B.Itm_ID
            WHERE A.SklTree_ID = ? ORDER BY A.ID
            """, [SQLValue(id)]).enumerated().map { index, row throws(DatabaseError) in
            DetailRow(
                index: index,
                values: [
                    .icon(
                        String(format: "Itm_%04d", try row.int("Itm_ID")),
                        DecorationQueries.displayName(try row.string("Jew_Name"), recipe: try DecorationQueries.recipe(in: row))
                    ),
                    .signedNumber(try row.int("Pt")),
                    .dashedNumber(try row.int("Slot")),
                ],
                links: [0 : Destination(module: .decoration, entryID: try row.int("Jew_ID"))]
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
                    .signedNumber(try row.int("Pt")),
                    .dashedNumber(try row.int("Slot")),
                    .number(try row.int("Def")),
                ],
                links: [0 : Destination(module: .armor, entryID: try row.int("Amr_ID"))]
            )
        }
        return detail
    }

    private static func trees(_ rows: [Row]) throws(DatabaseError) -> [SkillTree] {
        var skills: [Int : [SkillTree.Skill]] = [:]
        var names: [Int : String] = [:]
        for row in rows {
            let treeID = try row.int("SklTree_ID")
            names[treeID] = try row.string("SklTree_Name")
            skills[treeID, default: []].append(SkillTree.Skill(
                id: try row.int("Skl_ID"),
                name: try row.string("Skl_Name"),
                points: try row.int("Pt"),
                description: try row.string("Skl_Des")
            ))
        }
        return skills.keys.sorted().map { SkillTree(id: $0, name: names[$0] ?? "", skills: skills[$0] ?? []) }
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.Skl_ID, B.\(language.column("Skl_Name_")) AS Skl_Name, A.SklTree_ID,
               C.\(language.column("SklTree_Name_")) AS SklTree_Name, Pt,
               D.\(language.column("Skl_Des_")) AS Skl_Des
        FROM DB_Skl AS A
        JOIN ID_Skl_Name AS B ON A.Skl_ID = B.Skl_ID
        JOIN ID_SklTree_Name AS C ON A.SklTree_ID = C.SklTree_ID
        JOIN ID_Skl_Des AS D ON A.Skl_ID = D.Skl_ID
        """
    }
}
