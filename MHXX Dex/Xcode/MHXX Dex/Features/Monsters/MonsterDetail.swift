//
//  MonsterDetail.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import DexAppKit
import Foundation

/// The tables of a monster's detail, as in form `w`'s Weakness and Ailment panels.
///
/// Each query matches the exe's per-monster SELECT in `Tools/sql/u1704.sql` (lines 70–72),
/// written as JOINs. Trap rows add the trap's item name, which the exe shows only as an icon.
nonisolated enum MonsterDetailSection: CaseIterable, Sendable {
    case hitzone
    case ailment
    case trap

    var title: String {
        switch self {
        case .hitzone: String(localized: "Weakness", table: "Dex")
        case .ailment: String(localized: "Ailment", table: "Dex")
        case .trap: String(localized: "Trap", table: "Dex")
        }
    }

    /// Names the section's autosaved column layout.
    var autosaveName: String {
        "MonsterDetail.\(self)"
    }

    /// The hitzone grid's dozen columns sit close together, so its shaded cells form a chart.
    var columnSpacing: CGFloat? {
        self == .hitzone ? 4 : nil
    }

    var columns: [DetailColumn] {
        let duration = DetailColumn.number("Duration", title: String(localized: "Duration", table: "Dex"), width: 64)
        return switch self {
        case .hitzone: Self.hitzoneColumns
        case .ailment: [
            .name("Status", title: String(localized: "Status"), width: 120),
            duration,
            .number("TolInitial", title: String(localized: "ToleranceInitial", table: "Dex"), width: 104),
            .number("TolIncrease", title: String(localized: "ToleranceIncrease", table: "Dex"), width: 90),
            .number("TolMax", title: String(localized: "ToleranceMax", table: "Dex"), width: 100),
            .number("Damage", title: String(localized: "Damage", table: "Dex"), width: 56),
        ]
        case .trap: [
            .name("Trap", title: String(localized: "Trap", table: "Dex"), width: 140),
            .text("Effective", title: String(localized: "Effective"), width: 60),
            duration,
            .number("DurationEnraged", title: String(localized: "DurationEnraged", table: "Dex"), width: 110),
            .number("DurationFatigued", title: String(localized: "DurationFatigued", table: "Dex"), width: 110),
        ]
        }
    }

    /// The exe's hitzone headers are icons, drawn by its `CellPainting` handler.
    private static var hitzoneColumns: [DetailColumn] {
        let hitzone = { (id: String, title: String, icon: String) in
            DetailColumn.number(id, title: title, width: 32, headerIcon: icon)
        }
        var columns: [DetailColumn] = [
            .number("Number", title: "#", width: 24),
            .name("Part", title: String(localized: "Part", table: "Dex"), width: 120),
            .text("Condition", title: String(localized: "Condition"), width: 100),
            hitzone("Cut", String(localized: "Cut"), "Wpn_0101"),
            hitzone("Impact", String(localized: "Impact"), "Wpn_0501"),
            hitzone("Shot", String(localized: "Shot"), "Itm_0099"),
        ]
        for element in HitzoneElement.allCases {
            columns.append(hitzone(element.columnID, element.title, element.iconName))
        }
        columns.append(hitzone("Stun", String(localized: "Stun"), "Stat_10"))
        return columns
    }

    /// The section's rows for monster `monsterID`, in the exe's order.
    func rows(monsterID: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [DetailRow] {
        let rows = try await database.rows(sql(language), [SQLValue(monsterID)])
        return try rows.enumerated().map { index, row throws(DatabaseError) in
            DetailRow(index: index, values: try values(row), links: try links(row), styles: try styles(row))
        }
    }

    // MARK: Queries

    private func sql(_ language: GameLanguage) -> String {
        switch self {
        case .hitzone: """
            SELECT MonPart_Num, B.\(language.column("Mon_Part_")) AS MonPart_Name,
                   C.\(language.column("Mon_PartCond_")) AS MonPartCond_Name,
                   Cut, Impact, Shot, Fir, Wtr, Thd, Ice, Drg, Diz
            FROM DB_Mon_Weak AS A
            JOIN ID_Mon_Part AS B ON A.MonPart_ID = B.Mon_Part_ID
            JOIN ID_Mon_PartCond AS C ON A.MonPart_ID = C.Mon_Part_ID
            WHERE A.Mon_ID = ? ORDER BY A.MonPart_ID
            """
        // The exe hides status 12, whose icon isn't shipped.
        case .ailment: """
            SELECT Stat_ID, Duration, TolInitial, TolIncrease, TolMax, Damage
            FROM DB_Mon_Ail WHERE Mon_ID = ? AND Stat_ID <> 12 ORDER BY ID
            """
        // `IsEffect` is a star count (`ID_Star`): 1 is "☆", −1 "---". Traps 1–4 are items;
        // their icons match the item icons, and which monsters resist them confirms it (Gypceros
        // shrugs off flash bombs and shock traps, Cephadrome and Diablos fall to sonic bombs).
        case .trap: """
            SELECT A.Trap_ID, B.Star_White AS IsEffect_Text, Duration, DurationEnraged, DurationFatigued,
                   C.Itm_ID AS Trap_Itm_ID, C.\(language.column("Itm_Name_")) AS Trap_Name
            FROM DB_Mon_Trap AS A
            JOIN ID_Star AS B ON A.IsEffect = B.Star_ID
            LEFT JOIN ID_Itm_Name AS C ON C.Itm_ID = CASE A.Trap_ID
                WHEN 1 THEN 71 WHEN 2 THEN 84 WHEN 3 THEN 83 WHEN 4 THEN 72 END
            WHERE A.Mon_ID = ? ORDER BY A.ID
            """
        }
    }

    // MARK: Rows

    /// The row's values, one per column in `columns`.
    private func values(_ row: Row) throws(DatabaseError) -> [DetailValue] {
        switch self {
        case .hitzone:
            [
                .number(try row.int("MonPart_Num")),
                .text(try row.string("MonPart_Name")),
                .text(try row.optionalString("MonPartCond_Name") ?? ""),
            ] + (try Self.hitzoneValueColumns.map { column throws(DatabaseError) in
                DetailValue.dashedNumber(try row.int(column))
            })
        case .ailment: [
            .icon(String(format: "Stat_%02d", try row.int("Stat_ID")), Self.statusName(try row.int("Stat_ID"))),
            .dashedNumber(Self.wholeNumber(try row.double("Duration"))),
            .dashedNumber(try row.int("TolInitial")),
            .dashedNumber(try row.int("TolIncrease")),
            .dashedNumber(try row.int("TolMax")),
            .dashedNumber(try row.int("Damage")),
        ]
        case .trap: [
            .icon("Trap_\(try row.int("Trap_ID"))", try row.optionalString("Trap_Name") ?? String(localized: "Bait Meat")),
            .text(Self.blankingPlaceholder(try row.string("IsEffect_Text"))),
            .dashedNumber(Self.wholeNumber(try row.double("Duration"))),
            .dashedNumber(Self.wholeNumber(try row.double("DurationEnraged"))),
            .dashedNumber(Self.wholeNumber(try row.double("DurationFatigued"))),
        ]
        }
    }

    /// Where the row's cells lead, by column index. A trap row leads to its item.
    private func links(_ row: Row) throws(DatabaseError) -> [Int: Destination] {
        guard self == .trap, let itemID = try row.optionalInt("Trap_Itm_ID") else { return [:] }
        return [0: Destination(module: .item, entryID: itemID)]
    }

    /// How cells stand out, by column index: form `w`'s `CellFormatting` handler bolds
    /// physical hitzones of 45 and up and shades element hitzones by strength.
    private func styles(_ row: Row) throws(DatabaseError) -> [Int: TableCellStyle] {
        guard self == .hitzone else { return [:] }
        var styles: [Int: TableCellStyle] = [:]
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

    /// The `DB_Mon_Weak` columns after the part's number, name and condition, in table order.
    private static let hitzoneValueColumns = ["Cut", "Impact", "Shot"] + HitzoneElement.allCases.map(\.columnID) + ["Diz"]

    // MARK: Formatting

    /// The status's name. The exe shows only its icon (`Stat_nn`).
    private static func statusName(_ statID: Int) -> String {
        switch statID {
        case 6: String(localized: "Poison")
        case 7: String(localized: "Paralysis")
        case 8: String(localized: "Sleep")
        case 9: String(localized: "Blast")
        case 10: String(localized: "Stun")
        case 11: String(localized: "Exhaust")
        // Inferred from the data: 91 monsters have it, with tolerances of 40–60 rising to
        // 600–1,000, as mounting builds up.
        case 13: String(localized: "Mount")
        default: String(localized: "Status \(statID)")
        }
    }

    /// A duration in whole seconds, rounded half away from zero as the exe's `#,##0` does.
    private static func wholeNumber(_ value: Double) -> Int {
        Int(value.rounded())
    }

    /// The data uses `---` (ID −1) for "none".
    private static func blankingPlaceholder(_ text: String) -> String {
        text == "---" ? "–" : text
    }
}

/// The five elements of a hitzone, in the exe's column order.
nonisolated enum HitzoneElement: CaseIterable, Sendable {
    case fire, water, thunder, ice, dragon

    /// The `DB_Mon_Weak` column.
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

    /// `Stat_01`…`Stat_05`, which also mark weapon elements.
    var iconName: String {
        switch self {
        case .fire: "Stat_01"
        case .water: "Stat_02"
        case .thunder: "Stat_03"
        case .ice: "Stat_04"
        case .dragon: "Stat_05"
        }
    }

    /// Form `w`'s six shades, lightest first, from its constructor's `Color.FromArgb` calls.
    private var shades: [RGBColor] {
        switch self {
        case .fire: [RGBColor(255, 204, 204), RGBColor(255, 128, 128), RGBColor(255, 51, 51), RGBColor(255, 0, 0), RGBColor(179, 0, 0), RGBColor(128, 0, 0)]
        case .water: [RGBColor(204, 218, 255), RGBColor(153, 180, 255), RGBColor(76, 124, 255), RGBColor(26, 87, 255), RGBColor(0, 61, 229), RGBColor(0, 41, 153)]
        case .thunder: [RGBColor(255, 255, 220), RGBColor(255, 255, 160), RGBColor(255, 255, 0), RGBColor(204, 204, 0), RGBColor(153, 153, 0), RGBColor(102, 102, 0)]
        case .ice: [RGBColor(217, 255, 255), RGBColor(153, 255, 255), RGBColor(76, 255, 255), RGBColor(0, 229, 229), RGBColor(0, 179, 179), RGBColor(0, 128, 128)]
        case .dragon: [RGBColor(229, 204, 255), RGBColor(204, 153, 255), RGBColor(179, 102, 255), RGBColor(153, 51, 255), RGBColor(127, 0, 255), RGBColor(89, 0, 179)]
        }
    }

    /// The exe's shading: none below 5, then a darker shade at each of 5, 10, 15, 20, 25 and
    /// 30, with white text from 25, plus bold text from 20 so strong weaknesses read without color.
    func style(for value: Int) -> TableCellStyle? {
        guard value >= 5 else { return nil }
        let shade = min(value / 5, 6) - 1
        return TableCellStyle(background: shades[shade], textColor: shade >= 4 ? .white : .black, isBold: value >= 20)
    }
}

/// A monster's drops at one rank, as in one of form `w`'s twelve rank grids, which list items
/// from carves, shiny drops, capture and part breaks.
nonisolated struct MonsterDropRank: Hashable, Sendable {
    /// `ID_Rank`: 1–3 are low, high and G rank; 4–12 are the deviants' special ranks.
    let id: Int
    let name: String
    private(set) var rows: [DetailRow] = []

    static var columns: [DetailColumn] {
        [
            .name("Item", title: String(localized: "Item", table: "Dex"), width: 180),
            .number("Qty", title: String(localized: "Quantity", table: "Dex")),
            .number("Prob", title: String(localized: "Probability", table: "Dex"), width: 50),
            .text("Method", title: String(localized: "HowToObtain", table: "Dex"), width: 150),
        ]
    }

    /// Monster `monsterID`'s ranks that have drops, in rank order, each with its drops in the
    /// exe's order. One query stands in for the exe's twelve per-rank ones (u1704.sql lines
    /// 75–86), so switching ranks needs no reload.
    static func all(monsterID: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [MonsterDropRank] {
        let rows = try await database.rows("""
            SELECT A.Rank_ID, D.\(language.column("Rank_")) AS Rank, A.Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name,
                   Qty, Pct, C.\(language.column("Mon_GetItmType_")) AS Mon_GetItmType
            FROM DB_ItmtoMon AS A
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            JOIN ID_Mon_GetItmType AS C ON A.Mon_GetItmType_ID = C.Mon_GetItmType_ID
            JOIN ID_Rank AS D ON A.Rank_ID = D.Rank_ID
            WHERE A.Mon_ID = ? AND A.Itm_ID <> -1 ORDER BY A.Rank_ID, A.ID
            """, [SQLValue(monsterID)])
        var ranks: [MonsterDropRank] = []
        for row in rows {
            let rankID = try row.int("Rank_ID")
            if ranks.last?.id != rankID {
                ranks.append(MonsterDropRank(id: rankID, name: try row.string("Rank")))
            }
            let itemID = try row.int("Itm_ID")
            let last = ranks.count - 1
            ranks[last].rows.append(DetailRow(
                index: ranks[last].rows.count,
                values: [
                    .icon(String(format: "Itm_%04d", itemID), try row.string("Itm_Name")),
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
