//
//  RampageDecoration.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation

/// A Rampage decoration from `DB_RampDco` (Rampage slot levels 1–3).
struct RampageDecoration: RowDecodable, Hashable {
    let id: Int
    let name: String
    let slot: Int
    let color: Int
    let price: Int
    let rampageSkillID: Int
    let rampageSkillName: String
    let rampageSkillColor: Int
    let rampageSkillDescription: String

    var iconName: String {
        String(format: "RampDco_%d_%02d", slot, color)
    }

    var skillIconName: String {
        String(format: "RampSkl_%02d", rampageSkillColor)
    }

    var slotText: String {
        "Lv\(slot)"
    }

    init(row: Row) throws(DatabaseError) {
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

/// Queries and detail sections for `RampageDecoration`.
enum RampageDecorationQuery {
    static let slotLevels = 1...3

    static let sections = [
        DetailSectionSpec(id: "Skill", title: String(localized: "MHRRampageSkill", table: "Dex"), columns: [
            .name("Skill", title: String(localized: "MHRRampageSkill", table: "Dex"), width: 180),
            .text("Description", title: String(localized: "Description"), width: 260),
        ], autosaveName: "RampageDecorationDetail.skill"),
        DetailSectionSpec(id: "Materials", title: String(localized: "Produce", table: "Dex"), columns: [
            .name("Item", title: String(localized: "Item", table: "Dex"), width: 200),
            .number("Qty", title: String(localized: "Quantity", table: "Dex")),
        ], autosaveName: "RampageDecorationDetail.materials"),
    ]

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [RampageDecoration] {
        try await database.fetch(RampageDecoration.self, select(language) + " WHERE A.Valid = 1 ORDER BY A.RampDco_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> RampageDecoration? {
        try await database.fetchFirst(RampageDecoration.self, select(language) + " WHERE A.RampDco_ID = ?", [SQLValue(id)])
    }

    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let decoration = try await find(id, in: database, language: language) else { return nil }
        var detail = EntryDetail(iconName: decoration.iconName, title: decoration.name, text: decoration.rampageSkillDescription)
        detail.badges = ["\(String(localized: "Slot", table: "Dex")) \(decoration.slotText)"]
        detail.stats = [
            (String(localized: "Slot", table: "Dex"), decoration.slotText),
            (String(localized: "ProducePx", table: "Dex"), NumberText.dashForZero(decoration.price)),
        ]
        detail.rows["Skill"] = [
            DetailRow(
                index: 0,
                values: [.icon(decoration.skillIconName, decoration.rampageSkillName), .text(decoration.rampageSkillDescription)],
                links: [0 : Destination(module: .rampageSkill, entryID: decoration.rampageSkillID)]
            ),
        ]
        detail.rows["Materials"] = try await database.rows("""
            SELECT A.Itm_ID, I.Icon, I.Color, B.\(language.column("Itm_Name_")) AS Itm_Name, A.Qty
            FROM DB_ItmtoRampDco AS A
            JOIN DB_Itm AS I ON A.Itm_ID = I.Itm_ID
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.RampDco_ID = ?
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
        """
    }
}
