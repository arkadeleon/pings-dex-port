//
//  QuestReward.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import Foundation

/// A reward table of a quest (`DB_ItmtoQst.Type`), in the Windows app's order.
nonisolated enum QuestRewardLine: String, CaseIterable, Identifiable, Sendable {
    case a = "A"
    case b = "B"
    case c = "C"
    case d = "D"

    var id: Self { self }

    /// The Windows app's group box titles: "▲ A - Main Quest Reward Line 1", etc.
    var title: String {
        let name = switch self {
        case .a: String(localized: "MainQuestRewardLine1", table: "Dex")
        case .b: String(localized: "MainQuestRewardLine2", table: "Dex")
        case .c: String(localized: "SubQuestReward", table: "Dex")
        case .d: String(localized: "MainQuestRewardLine3", table: "Dex")
        }
        return "\(rawValue) - \(name)"
    }
}

/// One item in a quest's reward table.
nonisolated struct QuestReward: RowDecodable, Identifiable, Hashable {
    let id: Int
    let line: QuestRewardLine
    let itemID: Item.ID
    let itemName: String
    let quantity: Int
    /// 0–1.
    let chance: Double

    var itemIconName: String {
        String(format: "Itm_%04d", itemID)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("ID")
        line = QuestRewardLine(rawValue: try row.string("Type")) ?? .a
        itemID = try row.int("Itm_ID")
        itemName = try row.string("Itm_Name")
        quantity = try row.int("Qty")
        chance = try row.double("Pct")
    }

    /// Mirrors the Windows app's four per-line reward queries in one.
    static func all(for questID: Quest.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [QuestReward] {
        try await database.query("""
            SELECT A.ID, Type, A.Itm_ID, B.\(language.column(prefix: "Itm_Name_")) AS Itm_Name, Qty, Pct
            FROM DB_ItmtoQst AS A
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.Qst_ID = ? ORDER BY A.ID
            """, [SQLValue(questID)])
    }
}
