//
//  MonsterDetail.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation

/// The tables of a monster's detail after its ranked drops: hitzones and quests featuring it.
enum MonsterDetailSection: String, CaseIterable, Sendable {
    case hitzone
    case quest

    var title: String {
        switch self {
        case .hitzone: String(localized: "Weakness", table: "Dex")
        case .quest: String(localized: "Quest", table: "Dex")
        }
    }

    var autosaveName: String {
        "MonsterDetail.\(rawValue)"
    }

    /// The hitzone grid's columns sit close together so its shaded cells read as a chart.
    var columnSpacing: CGFloat? {
        self == .hitzone ? 4 : nil
    }

    var columns: [DetailColumn] {
        switch self {
        case .hitzone:
            Self.hitzoneColumns
        case .quest:
            [
                .name("Quest", title: String(localized: "Quest", table: "Dex")),
                .text("Level", title: String(localized: "Level", table: "Dex"), width: 96),
                .text("Type", title: String(localized: "TypeLabel", table: "Dex"), width: 84),
                .text("Location", title: String(localized: "Location", table: "Dex"), width: 120),
            ]
        }
    }

    private static var hitzoneColumns: [DetailColumn] {
        let hitzone = { (id: String, title: String, icon: String) in
            DetailColumn.number(id, title: title, width: 32, headerIcon: icon)
        }
        var columns: [DetailColumn] = [
            .number("Number", title: "#", width: 24),
            .name("Part", title: String(localized: "Part", table: "Dex"), width: 120),
            .text("Condition", title: String(localized: "Condition"), width: 110),
            hitzone("Cut", String(localized: "Cut"), "Wpn_0101"),
            hitzone("Impact", String(localized: "Impact"), "Wpn_0501"),
            hitzone("Shot", String(localized: "Shot"), "Wpn_1401"),
        ]
        for element in HitzoneElement.allCases {
            columns.append(hitzone(element.columnID, element.title, element.iconName))
        }
        columns.append(hitzone("Stun", String(localized: "Stun"), "Stat_10"))
        return columns
    }

    func rows(
        monsterID: Int,
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [DetailRow] {
        let parameters = self == .quest ? Array(repeating: SQLValue(monsterID), count: 11) : [SQLValue(monsterID)]
        let rows = try await database.rows(sql(language), parameters)
        return try rows.enumerated().map { index, row throws(DatabaseError) in
            DetailRow(index: index, values: try values(row), links: try links(row), styles: try styles(row))
        }
    }

    // MARK: - Queries

    private func sql(_ language: GameLanguage) -> String {
        func col(_ prefix: String) -> String { language.column(prefix) }
        switch self {
        case .hitzone:
            return """
            SELECT A.MonPart_Num, B.\(col("Mon_Part_")) AS MonPart_Name,
                   C.\(col("Mon_PartCond_")) AS MonPartCond_Name,
                   A.Cut, A.Impact, A.Shot, A.Fir, A.Wtr, A.Thd, A.Ice, A.Drg, A.Diz
            FROM DB_Mon_Weak AS A
            JOIN ID_Mon_Part AS B ON A.MonPart_ID = B.Mon_Part_ID
            JOIN ID_Mon_PartCond AS C ON A.MonPart_ID = C.Mon_Part_ID
            WHERE A.Mon_ID = ? ORDER BY A.MonPart_ID
            """
        case .quest:
            let slots = (1...11).map { "A.Mon\($0)_ID = ?" }.joined(separator: " OR ")
            return """
            SELECT A.Qst_ID, B.\(col("Qst_Name_")) AS Qst_Name, C.\(col("Qst_Lv_")) AS Qst_Lv,
                   D.\(col("Qst_Type_")) AS Qst_Type, A.Loc_ID, E.\(col("Loc_Name_")) AS Loc_Name
            FROM DB_Qst AS A
            JOIN ID_Qst_Name AS B ON A.Qst_ID = B.Qst_ID
            JOIN ID_Qst_Lv AS C ON A.Qst_Lv_ID = C.Qst_Lv_ID
            JOIN ID_Qst_Type AS D ON A.Qst_Type_ID = D.Qst_Type_ID
            JOIN ID_Loc_Name AS E ON A.Loc_ID = E.Loc_ID
            WHERE \(slots)
            ORDER BY A.Qst_Lv_ID, A.Qst_ID
            """
        }
    }

    // MARK: - Rows

    private func values(_ row: Row) throws(DatabaseError) -> [DetailValue] {
        switch self {
        case .hitzone:
            let rawCondition = try row.optionalString("MonPartCond_Name") ?? ""
            let condition = rawCondition == "---" ? "" : rawCondition
            return [
                .number(try row.int("MonPart_Num")),
                .text(try row.string("MonPart_Name")),
                .text(condition),
            ] + (try Self.hitzoneValueColumns.map { column throws(DatabaseError) in
                DetailValue.dashedNumber(try row.int(column))
            })
        case .quest:
            let location = try row.string("Loc_Name")
            return [
                .text(try row.string("Qst_Name")),
                .text(try row.string("Qst_Lv")),
                .text(try row.string("Qst_Type")),
                .text(location == "---" ? "–" : location),
            ]
        }
    }

    private func links(_ row: Row) throws(DatabaseError) -> [Int : Destination] {
        guard self == .quest else { return [:] }
        var result: [Int : Destination] = [0: Destination(module: .quest, entryID: try row.int("Qst_ID"))]
        let locID = try row.int("Loc_ID")
        if locID > 0 {
            result[3] = Destination(module: .location, entryID: locID)
        }
        return result
    }

    private func styles(_ row: Row) throws(DatabaseError) -> [Int : TableCellStyle] {
        guard self == .hitzone else { return [:] }
        var styles: [Int : TableCellStyle] = [:]
        for (index, column) in Self.hitzoneValueColumns.enumerated() {
            let value = try row.int(column)
            if let element = HitzoneElement.allCases.first(where: { $0.columnID == column }) {
                styles[3 + index] = element.style(for: value)
            } else if column != "Diz", value >= 45 {
                styles[3 + index] = TableCellStyle(isBold: true)
            }
        }
        return styles
    }

    private static let hitzoneValueColumns = ["Cut", "Impact", "Shot"] + HitzoneElement.allCases.map(\.columnID) + ["Diz"]
}

/// The five elemental hitzone columns, in display order.
enum HitzoneElement: CaseIterable, Sendable {
    case fire, water, thunder, ice, dragon

    var columnID: String {
        switch self {
        case .fire: "Fir"
        case .water: "Wtr"
        case .thunder: "Thd"
        case .ice: "Ice"
        case .dragon: "Drg"
        }
    }

    var title: String {
        switch self {
        case .fire: String(localized: "Fire")
        case .water: String(localized: "Water")
        case .thunder: String(localized: "Thunder")
        case .ice: String(localized: "Ice")
        case .dragon: String(localized: "Dragon")
        }
    }

    var iconName: String {
        switch self {
        case .fire: "Stat_01"
        case .water: "Stat_02"
        case .thunder: "Stat_03"
        case .ice: "Stat_04"
        case .dragon: "Stat_05"
        }
    }

    private var shades: [RGBColor] {
        switch self {
        case .fire: [RGBColor(255, 204, 204), RGBColor(255, 128, 128), RGBColor(255, 51, 51), RGBColor(255, 0, 0), RGBColor(179, 0, 0), RGBColor(128, 0, 0)]
        case .water: [RGBColor(204, 218, 255), RGBColor(153, 180, 255), RGBColor(76, 124, 255), RGBColor(26, 87, 255), RGBColor(0, 61, 229), RGBColor(0, 41, 153)]
        case .thunder: [RGBColor(255, 255, 220), RGBColor(255, 255, 160), RGBColor(255, 255, 0), RGBColor(204, 204, 0), RGBColor(153, 153, 0), RGBColor(102, 102, 0)]
        case .ice: [RGBColor(217, 255, 255), RGBColor(153, 255, 255), RGBColor(76, 255, 255), RGBColor(0, 229, 229), RGBColor(0, 179, 179), RGBColor(0, 128, 128)]
        case .dragon: [RGBColor(229, 204, 255), RGBColor(204, 153, 255), RGBColor(179, 102, 255), RGBColor(153, 51, 255), RGBColor(127, 0, 255), RGBColor(89, 0, 179)]
        }
    }

    /// Shades elemental hitzones by strength (5…30+), bolding from 20 so strong weaknesses read without color.
    func style(for value: Int) -> TableCellStyle? {
        guard value >= 5 else { return nil }
        let shade = min(value / 5, 6) - 1
        return TableCellStyle(background: shades[shade], textColor: shade >= 4 ? .white : .black, isBold: value >= 20)
    }
}

/// A monster's drops at one rank (Low, High, or Master).
struct MonsterDropRank: Hashable, Sendable {
    let id: Int
    let name: String
    var rows: [DetailRow] = []
}

/// Queries for `DB_ItmtoMon`.
enum MonsterDropQuery {
    static var columns: [DetailColumn] {
        [
            .name("Item", title: String(localized: "Item", table: "Dex"), width: 180),
            .number("Qty", title: String(localized: "Quantity", table: "Dex")),
            .number("Prob", title: String(localized: "Probability", table: "Dex"), width: 54),
            .text("Method", title: String(localized: "HowToObtain", table: "Dex"), width: 160),
        ]
    }

    static func all(
        monsterID: Int,
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [MonsterDropRank] {
        let rows = try await database.rows("""
            SELECT A.Rank_ID, D.\(language.column("Rank_")) AS Rank,
                   A.Itm_ID, I.Icon, I.Color, B.\(language.column("Itm_Name_")) AS Itm_Name,
                   A.Qty, A.Pct, C.\(language.column("Mon_GetItmType_")) AS Mon_GetItmType
            FROM DB_ItmtoMon AS A
            JOIN DB_Itm AS I ON A.Itm_ID = I.Itm_ID
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            JOIN ID_Mon_GetItmType AS C ON A.Mon_GetItmType_ID = C.Mon_GetItmType_ID
            JOIN ID_Rank AS D ON A.Rank_ID = D.Rank_ID
            WHERE A.Mon_ID = ? AND A.Itm_ID > 0
            ORDER BY A.Rank_ID, A.ID
            """, [SQLValue(monsterID)])
        var ranks: [MonsterDropRank] = []
        for row in rows {
            let rankID = try row.int("Rank_ID")
            if ranks.last?.id != rankID {
                ranks.append(MonsterDropRank(id: rankID, name: try row.string("Rank")))
            }
            let itemID = try row.int("Itm_ID")
            let icon = ItemQuery.iconName(icon: try row.int("Icon"), color: try row.int("Color"))
            let last = ranks.count - 1
            ranks[last].rows.append(DetailRow(
                index: ranks[last].rows.count,
                values: [
                    .icon(icon, try row.string("Itm_Name")),
                    .number(try row.int("Qty")),
                    .percent(try row.double("Pct")),
                    .text(try row.string("Mon_GetItmType")),
                ],
                links: [0: Destination(module: .item, entryID: itemID)]
            ))
        }
        return ranks
    }
}
