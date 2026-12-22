//
//  RampageSkill.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation

/// A Rampage skill from `DB_RampSkl`.
struct RampageSkill: RowDecodable, Hashable {
    let id: Int
    let name: String
    let description: String
    let color: Int

    var iconName: String {
        String(format: "RampSkl_%02d", color)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("RampSkl_ID")
        name = try row.string("RampSkl_Name")
        description = try row.string("RampSkl_Des")
        color = try row.int("Color")
    }
}

/// Queries and detail sections for `RampageSkill`.
enum RampageSkillQuery {
    static let sections = [
        DetailSectionSpec(id: "Materials", title: String(localized: "Produce", table: "Dex"), columns: [
            .name("Item", title: String(localized: "Item", table: "Dex"), width: 200),
            .number("Qty", title: String(localized: "Quantity", table: "Dex")),
        ], autosaveName: "RampageSkillDetail.materials"),
        DetailSectionSpec(id: "Decorations", title: String(localized: "MHRRampageDecoration", table: "Dex"), columns: [
            .name("Decoration", title: String(localized: "MHRRampageDecoration", table: "Dex"), width: 200),
            .text("Slot", title: String(localized: "Slot", table: "Dex"), width: 54),
        ], autosaveName: "RampageSkillDetail.decorations"),
        DetailSectionSpec(id: "Weapons", title: String(localized: "Weapon", table: "Dex"), columns: [
            .name("Weapon", title: String(localized: "Weapon", table: "Dex"), width: 200),
            .number("Rare", title: String(localized: "Rare", table: "Dex"), width: 48),
            .number("Atk", title: String(localized: "Attack", table: "Dex"), width: 54),
        ], autosaveName: "RampageSkillDetail.weapons"),
    ]

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [RampageSkill] {
        try await database.fetch(RampageSkill.self, select(language) + " WHERE A.Valid = 1 ORDER BY A.RampSkl_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> RampageSkill? {
        try await database.fetchFirst(RampageSkill.self, select(language) + " WHERE A.RampSkl_ID = ?", [SQLValue(id)])
    }

    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let skill = try await find(id, in: database, language: language) else { return nil }
        var detail = EntryDetail(iconName: skill.iconName, title: skill.name, text: skill.description)
        detail.rows["Materials"] = try await database.rows("""
            SELECT A.Itm_ID, I.Icon, I.Color, B.\(language.column("Itm_Name_")) AS Itm_Name, A.Qty
            FROM DB_ItmtoRampSkl AS A
            JOIN DB_Itm AS I ON A.Itm_ID = I.Itm_ID
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.RampSkl_ID = ?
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
        detail.rows["Decorations"] = try await database.rows("""
            SELECT A.RampDco_ID, A.Slot, A.Color, N.\(language.column("RampDco_Name_")) AS RampDco_Name
            FROM DB_RampDco AS A
            JOIN ID_RampDco_Name AS N ON A.RampDco_ID = N.RampDco_ID
            WHERE A.RampSkl_ID = ? AND A.Valid = 1
            ORDER BY A.Slot, A.RampDco_ID
            """, [SQLValue(id)]).enumerated().map { index, row throws(DatabaseError) in
            let dcoID = try row.int("RampDco_ID")
            let slot = try row.int("Slot")
            let icon = String(format: "RampDco_%d_%02d", slot, try row.int("Color"))
            return DetailRow(
                index: index,
                values: [.icon(icon, try row.string("RampDco_Name")), .text("Lv\(slot)")],
                links: [0 : Destination(module: .rampageDecoration, entryID: dcoID)]
            )
        }
        detail.rows["Weapons"] = try await database.rows("""
            SELECT A.Wpn_ID, W.Wpn_Type_ID, W.Rare, W.Atk, N.\(language.column("Wpn_Name_")) AS Wpn_Name
            FROM DB_WpntoRampSkl AS A
            JOIN DB_Wpn AS W ON A.Wpn_ID = W.Wpn_ID
            JOIN ID_Wpn_Name AS N ON A.Wpn_ID = N.Wpn_ID
            WHERE A.RampSkl_ID = ? AND W.Valid = 1
            ORDER BY W.Wpn_Type_ID, A.Wpn_ID
            """, [SQLValue(id)]).enumerated().map { index, row throws(DatabaseError) in
            let weaponID = try row.int("Wpn_ID")
            let icon = String(format: "Wpn_%02d%02d", try row.int("Wpn_Type_ID"), try row.int("Rare"))
            return DetailRow(
                index: index,
                values: [
                    .icon(icon, try row.string("Wpn_Name")),
                    .number(try row.int("Rare")),
                    .dashedNumber(try row.int("Atk")),
                ],
                links: [0 : Destination(module: .weapon, entryID: weaponID)]
            )
        }
        return detail
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.RampSkl_ID, N.\(language.column("RampSkl_Name_")) AS RampSkl_Name,
               D.\(language.column("RampSkl_Des_")) AS RampSkl_Des, A.Color
        FROM DB_RampSkl AS A
        JOIN ID_RampSkl_Name AS N ON A.RampSkl_ID = N.RampSkl_ID
        JOIN ID_RampSkl_Des AS D ON A.RampSkl_ID = D.RampSkl_ID
        """
    }
}
