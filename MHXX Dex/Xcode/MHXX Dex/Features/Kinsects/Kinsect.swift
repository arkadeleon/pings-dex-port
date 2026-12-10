//
//  Kinsect.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/20.
//

import DexAppKit
import Foundation
import MHDexKit

/// A kinsect from `DB_ISKinsect` with its name, as form `y`'s tree lists them.
nonisolated struct Kinsect: RowDecodable, Hashable, Sendable {
    let id: Int
    let name: String
    /// 31 or 32, which picks the icon as a weapon class does (`Wpn_3101`, `Wpn_3201`). The data
    /// doesn't name it.
    let type: Int
    let rarity: Int
    /// The picture's name in `EquipmentImages.xcassets`.
    let imageName: String

    var iconName: String {
        String(format: "Wpn_%02d%02d", type, rarity)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("ISKinsect_ID")
        name = try row.string("ISKinsect_Name")
        type = try row.int("Type")
        rarity = try row.int("Rare")
        imageName = try row.string("ImgFile")
    }

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Kinsect] {
        try await database.fetch(Kinsect.self, select(language) + " ORDER BY A.ISKinsect_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Kinsect? {
        try await database.fetchFirst(Kinsect.self, select(language) + " WHERE A.ISKinsect_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.ISKinsect_ID, B.\(language.column("ISKinsect_Name_")) AS ISKinsect_Name, Type, Rare, ImgFile
        FROM DB_ISKinsect AS A
        JOIN ID_ISKinsect_Name AS B ON A.ISKinsect_ID = B.ISKinsect_ID
        """
    }

    // MARK: Detail

    static let sections = [
        DetailSectionSpec(id: "Materials", title: String(localized: "Upgrade", table: "Dex"), columns: [
            .name("Item", title: String(localized: "Item", table: "Dex"), width: 200),
            .number("Qty", title: String(localized: "Quantity", table: "Dex")),
        ], autosaveName: "KinsectDetail.materials"),
        DetailSectionSpec(id: "ExtractSkills", title: String(localized: "ExtractSkill", table: "Dex"), columns: [
            .name("ExtractSkill", title: String(localized: "ExtractSkill", table: "Dex"), width: 200),
        ], autosaveName: "KinsectDetail.extractSkills"),
        DetailSectionSpec(id: "BugSkills", title: String(localized: "BugSkill", table: "Dex"), columns: [
            .name("BugSkill", title: String(localized: "BugSkill", table: "Dex"), width: 200),
        ], autosaveName: "KinsectDetail.bugSkills"),
        DetailSectionSpec(id: "UpgradesFrom", title: String(localized: "Upgrades From"), columns: [
            .name("Kinsect", title: String(localized: "Kinsect", table: "Dex"), width: 200),
        ], autosaveName: "KinsectDetail.upgradesFrom"),
        DetailSectionSpec(id: "UpgradesTo", title: String(localized: "Upgrades To"), columns: [
            .name("Kinsect", title: String(localized: "Kinsect", table: "Dex"), width: 200),
        ], autosaveName: "KinsectDetail.upgradesTo"),
    ]

    /// Form `y`'s panels for the selected kinsect: its picture, upgrade materials, extract and
    /// bug skills (its three queries, written as JOINs), plus where it sits in the tree.
    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let kinsect = try await find(id, in: database, language: language) else { return nil }
        var detail = EntryDetail(iconName: kinsect.iconName, title: kinsect.name)
        detail.badges = [BadgeView.rarity(kinsect.rarity)]
        detail.pictures = [(kinsect.imageName, nil)]
        detail.rows["Materials"] = try await database.rows("""
            SELECT A.Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, Qty
            FROM DB_ItmtoISKinsect AS A JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.ISKinsect_ID = ? ORDER BY A.ID
            """, [SQLValue(id)]).enumerated().map { index, row throws(DatabaseError) in
            let itemID = try row.int("Itm_ID")
            // The exe's quantity format is `0;-;-`.
            return DetailRow(
                index: index,
                values: [.icon(String(format: "Itm_%04d", itemID), try row.string("Itm_Name")), .dashedNumber(try row.int("Qty"))],
                links: [0: Destination(module: .item, entryID: itemID)]
            )
        }
        for (section, table, key) in [("ExtractSkills", "ExtractSkill", "ISKinsect_ExtractSkill"), ("BugSkills", "BugSkill", "ISKinsect_BugSkill")] {
            detail.rows[section] = try await database.rows("""
                SELECT B.\(language.column("\(key)_")) AS Name
                FROM DB_ISKinsect\(table) AS A JOIN ID_\(key) AS B ON A.\(key)_ID = B.\(key)_ID
                WHERE A.ISKinsect_ID = ? ORDER BY A.ID
                """, [SQLValue(id)]).enumerated().map { index, row throws(DatabaseError) in
                DetailRow(index: index, values: [.text(try row.string("Name"))])
            }
        }
        let parents = KinsectTree.upgrades.filter { $0.value.contains(id) }.map(\.key)
        detail.rows["UpgradesFrom"] = try await treeRows(parents, in: database, language: language)
        detail.rows["UpgradesTo"] = try await treeRows(KinsectTree.upgrades[id] ?? [], in: database, language: language)
        return detail
    }

    private static func treeRows(_ ids: [Int], in database: Database, language: GameLanguage) async throws(DatabaseError) -> [DetailRow] {
        var rows: [DetailRow] = []
        for id in ids {
            guard let kinsect = try await find(id, in: database, language: language) else { continue }
            rows.append(DetailRow(index: rows.count, values: [.icon(kinsect.iconName, kinsect.name)], links: [0: Destination(module: .kinsect, entryID: id)]))
        }
        return rows
    }
}

/// The kinsect upgrade tree, which the exe hard-codes in form `y` (`DB_ISKinsect` has no parent
/// column). `Tools/extract_kinsect_tree.py` extracted it into `KinsectTree.json`
/// (`{"<ISKinsect_ID>": [<upgrade ISKinsect_ID>, …]}`), children in the exe's order. The form adds
/// the roots 1, 128, 255, 256 and 257, the kinsects nothing upgrades into, in ID order.
nonisolated enum KinsectTree {
    static let upgrades: [Int: [Int]] = {
        guard let url = Bundle.main.url(forResource: "KinsectTree", withExtension: "json") else { return [:] }
        return (try? WeaponTree.decode(Data(contentsOf: url))) ?? [:]
    }()
}
