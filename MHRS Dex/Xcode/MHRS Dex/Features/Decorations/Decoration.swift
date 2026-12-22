//
//  Decoration.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation

/// A standard decoration from `DB_Dco` (slot levels 1–4).
struct Decoration: RowDecodable, Hashable {
    let id: Int
    let name: String
    let icon: Int
    let color: Int
    let slot: Int
    let price: Int
    let skillTreeID: Int
    let skillTreeName: String
    let skillTreeColor: Int
    let skillLevel: Int

    var iconName: String {
        String(format: "Itm_%03d_%02d", icon, color)
    }

    var skillIconName: String {
        String(format: "SklTree_%02d", skillTreeColor)
    }

    var slotText: String {
        "Lv\(slot)"
    }

    init(row: Row) throws(DatabaseError) {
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

/// Queries and detail sections for `Decoration`.
enum DecorationQuery {
    static let slotLevels = 1...4

    static let sections = [
        DetailSectionSpec(id: "Skills", title: String(localized: "Skill", table: "Dex"), columns: [
            .name("Skill", title: String(localized: "Skill", table: "Dex"), width: 200),
            .number("Lv", title: String(localized: "Level"), width: 54),
        ], autosaveName: "DecorationDetail.skills"),
        DetailSectionSpec(id: "Materials", title: String(localized: "Produce", table: "Dex"), columns: [
            .name("Item", title: String(localized: "Item", table: "Dex"), width: 200),
            .number("Qty", title: String(localized: "Quantity", table: "Dex")),
        ], autosaveName: "DecorationDetail.materials"),
    ]

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Decoration] {
        try await database.fetch(Decoration.self, select(language) + " WHERE A.Valid = 1 ORDER BY A.Dco_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Decoration? {
        try await database.fetchFirst(Decoration.self, select(language) + " WHERE A.Dco_ID = ?", [SQLValue(id)])
    }

    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let decoration = try await find(id, in: database, language: language) else { return nil }
        var detail = EntryDetail(iconName: decoration.iconName, title: decoration.name)
        detail.badges = ["\(String(localized: "Slot", table: "Dex")) \(decoration.slotText)"]
        detail.stats = [
            (String(localized: "Slot", table: "Dex"), decoration.slotText),
            (String(localized: "ProducePx", table: "Dex"), NumberText.dashForZero(decoration.price)),
        ]
        detail.rows["Skills"] = [
            DetailRow(
                index: 0,
                values: [.icon(decoration.skillIconName, decoration.skillTreeName), .number(decoration.skillLevel)],
                links: [0 : Destination(module: .skill, entryID: decoration.skillTreeID)]
            ),
        ]
        detail.rows["Materials"] = try await database.rows("""
            SELECT A.Itm_ID, I.Icon, I.Color, B.\(language.column("Itm_Name_")) AS Itm_Name, A.Qty
            FROM DB_ItmtoDco AS A
            JOIN DB_Itm AS I ON A.Itm_ID = I.Itm_ID
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.Dco_ID = ?
            ORDER BY A.ID
            """, [SQLValue(id)]).enumerated().map { index, row throws(DatabaseError) in
            let itemID = try row.int("Itm_ID")
            let icon = String(format: "Itm_%03d_%02d", try row.int("Icon"), try row.int("Color"))
            return DetailRow(
                index: index,
                values: [.icon(icon, try row.string("Itm_Name")), .number(try row.int("Qty"))],
                links: [0 : Destination(module: .item, entryID: itemID)]
            )
        }
        return detail
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.Dco_ID, N.\(language.column("Dco_Name_")) AS Dco_Name, A.Icon, A.Color, A.Slot, A.Price,
               A.SklTree1_ID, SN.\(language.column("SklTree_Name_")) AS SklTree_Name,
               ST.Color AS SklTree_Color, A.SklTree1_Pt
        FROM DB_Dco AS A
        JOIN ID_Dco_Name AS N ON A.Dco_ID = N.Dco_ID
        JOIN DB_SklTree AS ST ON A.SklTree1_ID = ST.SklTree_ID
        JOIN ID_SklTree_Name AS SN ON A.SklTree1_ID = SN.SklTree_ID
        """
    }
}
