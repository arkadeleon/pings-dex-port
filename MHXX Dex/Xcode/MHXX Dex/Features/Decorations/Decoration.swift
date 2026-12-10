//
//  Decoration.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import DexAppKit
import Foundation

/// A decoration recipe from `DB_Jew`, as form `j`'s list shows it. 33 decorations have two
/// recipes, each its own `Jew_ID` with its own materials; the exe lists all 275 rows, and so
/// does the port, numbering the recipes.
nonisolated struct Decoration: RowDecodable, Hashable {
    struct SkillPoints: Hashable, Sendable {
        let treeID: Int
        let treeName: String
        let points: Int
    }

    let id: Int
    /// The decoration item, whose page it also has.
    let itemID: Int
    let name: String
    let slots: Int
    let price: Int
    /// One or two skill trees; `DB_Jew.SklTree2_ID` is −1 for one.
    let skills: [SkillPoints]
    /// 1 or 2 when the decoration has two recipes, otherwise `nil`.
    var recipe: Int?

    static let slotCounts = 1...3

    var iconName: String {
        String(format: "Itm_%04d", itemID)
    }

    /// The name, with the recipe's number when there are two.
    var displayName: String {
        Self.displayName(name, recipe: recipe)
    }

    static func displayName(_ name: String, recipe: Int?) -> String {
        recipe.map { String(localized: "\(name) (Recipe \($0))") } ?? name
    }

    /// SQL columns `Recipe` and `Recipes` for the `DB_Jew` row aliased `jewel`: which of its
    /// item's recipes it is, and how many there are, so other tables can number them too.
    static func recipeColumns(_ jewel: String) -> String {
        """
        (SELECT count(*) FROM DB_Jew AS R WHERE R.Itm_ID = \(jewel).Itm_ID AND R.Jew_ID <= \(jewel).Jew_ID) AS Recipe,
        (SELECT count(*) FROM DB_Jew AS R WHERE R.Itm_ID = \(jewel).Itm_ID) AS Recipes
        """
    }

    /// The recipe number from `recipeColumns`, or `nil` for a decoration with one recipe.
    static func recipe(in row: Row) throws(DatabaseError) -> Int? {
        try row.int("Recipes") > 1 ? try row.int("Recipe") : nil
    }

    func skillName(_ index: Int) -> String {
        skills.indices.contains(index) ? skills[index].treeName : "–"
    }

    func skillPoints(_ index: Int) -> Int {
        skills.indices.contains(index) ? skills[index].points : 0
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Jew_ID")
        itemID = try row.int("Itm_ID")
        name = try row.string("Jew_Name")
        slots = try row.int("Slot")
        price = try row.int("Price")
        var skills: [SkillPoints] = []
        for n in 1...2 where try row.int("SklTree\(n)_ID") > 0 {
            skills.append(SkillPoints(treeID: try row.int("SklTree\(n)_ID"), treeName: try row.string("SklTree\(n)_Name"), points: try row.int("SklTree\(n)_Pt")))
        }
        self.skills = skills
    }

    /// Form `j`'s list, in `Jew_ID` order, with the recipes numbered.
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Decoration] {
        numbered(try await database.fetch(Decoration.self, select(language) + " ORDER BY A.Jew_ID"))
    }

    /// The decoration recipe with ID `id`, numbered among its item's recipes.
    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Decoration? {
        let recipes = numbered(try await database.fetch(Decoration.self, select(language) + " WHERE A.Itm_ID = (SELECT Itm_ID FROM DB_Jew WHERE Jew_ID = ?) ORDER BY A.Jew_ID", [SQLValue(id)]))
        return recipes.first { $0.id == id }
    }

    private static func numbered(_ decorations: [Decoration]) -> [Decoration] {
        let counts = Dictionary(grouping: decorations, by: \.itemID).mapValues(\.count)
        var seen: [Int: Int] = [:]
        return decorations.map { decoration in
            var decoration = decoration
            if counts[decoration.itemID, default: 0] > 1 {
                seen[decoration.itemID, default: 0] += 1
                decoration.recipe = seen[decoration.itemID]
            }
            return decoration
        }
    }

    /// Form `j`'s query, written as JOINs (every tree column joins `ID_SklTree_Name`, whose −1
    /// row is "---").
    private static func select(_ language: GameLanguage) -> String {
        let tree = language.column("SklTree_Name_")
        return """
            SELECT A.Jew_ID, A.Itm_ID, B.\(language.column("Itm_Name_")) AS Jew_Name, Slot, Price,
                   SklTree1_ID, C.\(tree) AS SklTree1_Name, SklTree1_Pt, SklTree2_ID, D.\(tree) AS SklTree2_Name, SklTree2_Pt
            FROM DB_Jew AS A
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            JOIN ID_SklTree_Name AS C ON A.SklTree1_ID = C.SklTree_ID
            JOIN ID_SklTree_Name AS D ON A.SklTree2_ID = D.SklTree_ID
            """
    }

    // MARK: Detail

    /// The detail's tables: the decoration item, its skill points, then its materials
    /// (u1704.sql line 55, written as a JOIN).
    static let sections = [
        DetailSectionSpec(id: "Item", title: String(localized: "Item", table: "Dex"), columns: [
            .name("Item", title: String(localized: "Item", table: "Dex"), width: 200),
        ], autosaveName: "DecorationDetail.item"),
        DetailSectionSpec(id: "Skills", title: String(localized: "SkillTree", table: "Dex"), columns: [
            .name("SkillTree", title: String(localized: "SkillTree", table: "Dex"), width: 180),
            .number("Pt", title: String(localized: "Point", table: "Dex")),
        ], autosaveName: "DecorationDetail.skills"),
        DetailSectionSpec(id: "Materials", title: String(localized: "Produce", table: "Dex"), columns: [
            .name("Item", title: String(localized: "Item", table: "Dex"), width: 180),
            .number("Qty", title: String(localized: "Quantity", table: "Dex")),
        ], autosaveName: "DecorationDetail.materials"),
    ]

    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let decoration = try await find(id, in: database, language: language) else { return nil }
        var detail = EntryDetail(iconName: decoration.iconName, title: decoration.name)
        detail.badges = decoration.recipe.map { [String(localized: "Recipe \($0)")] } ?? []
        detail.stats = [
            (String(localized: "Slot", table: "Dex"), NumberText.dashForZero(decoration.slots)),
            (String(localized: "BuyPx", table: "Dex"), NumberText.dashForZero(decoration.price)),
        ]
        detail.rows["Item"] = [DetailRow(index: 0, values: [.icon(decoration.iconName, decoration.name)], links: [0: Destination(module: .item, entryID: decoration.itemID)])]
        detail.rows["Skills"] = decoration.skills.enumerated().map { index, skill in
            DetailRow(index: index, values: [.text(skill.treeName), .signedNumber(skill.points)], links: [0: Destination(module: .skill, entryID: skill.treeID)])
        }
        detail.rows["Materials"] = try await database.rows("""
            SELECT A.Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, Qty
            FROM DB_ItmtoJew AS A JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.Jew_ID = ? ORDER BY A.ID
            """, [SQLValue(id)]).enumerated().map { index, row throws(DatabaseError) in
            let itemID = try row.int("Itm_ID")
            return DetailRow(index: index, values: [.icon(String(format: "Itm_%04d", itemID), try row.string("Itm_Name")), .number(try row.int("Qty"))],
                             links: [0: Destination(module: .item, entryID: itemID)])
        }
        return detail
    }
}
