//
//  GuildQuest.swift
//  MH4G Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation

/// A monster that appears in MH4G Guild Quests (`DB_ItmtoGid`).
struct GuildQuestMonster: RowDecodable, Hashable, Sendable {
    let id: Int
    let name: String

    var iconName: String {
        String(format: "Mon_S_%03d", id)
    }

    var largeIconName: String {
        String(format: "Mon_B_%03d", id)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Mon_ID")
        name = try row.string("Mon_Name")
    }
}

/// Guild Quest level tiers (`DB_ItmtoGid.Rank`, `1–11`).
enum GuildQuestRank: Int, CaseIterable, Sendable {
    case lv1To15 = 1
    case lv16To30
    case lv31To45
    case lv46To60
    case lv61To75
    case lv76To85
    case lv86To100
    case lv101To115
    case lv116To125
    case lv126To135
    case lv136To140

    var rangeText: String {
        switch self {
        case .lv1To15: "1–15"
        case .lv16To30: "16–30"
        case .lv31To45: "31–45"
        case .lv46To60: "46–60"
        case .lv61To75: "61–75"
        case .lv76To85: "76–85"
        case .lv86To100: "86–100"
        case .lv101To115: "101–115"
        case .lv116To125: "116–125"
        case .lv126To135: "126–135"
        case .lv136To140: "136–140"
        }
    }

    var title: String {
        "\(String(localized: "Level", table: "Dex")) \(rangeText)"
    }
}

/// Guild Quest reward categories (`DB_ItmtoGid.Type`, `1–3`).
enum GuildQuestRewardType: Int, CaseIterable, Sendable {
    case base = 1
    case monster = 2
    case line2 = 3

    var title: String {
        switch self {
        case .base: String(localized: "BaseReward", table: "Dex")
        case .monster: String(localized: "MonsterReward", table: "Dex")
        case .line2: String(localized: "MainQuestRewardLine2", table: "Dex")
        }
    }

    var iconName: String {
        "GidType_\(rawValue)"
    }

    var autosaveName: String {
        "GuildQuestDetail.type\(rawValue)"
    }
}

/// One reward row in `DB_ItmtoGid`.
struct GuildQuestReward: RowDecodable, Hashable, Sendable {
    let id: Int
    let itemID: Int
    let itemName: String
    let quantity: Int
    let probability: Double
    let rank: Int
    let type: Int

    init(row: Row) throws(DatabaseError) {
        id = try row.int("ID")
        itemID = try row.int("Itm_ID")
        itemName = try row.string("Itm_Name")
        quantity = try row.int("Qty")
        probability = try row.double("Pct")
        rank = try row.int("Rank")
        type = try row.int("Type")
    }

    func detailRow(index: Int) -> DetailRow {
        DetailRow(
            index: index,
            values: [
                .icon(String(format: "Itm_%04d", itemID), itemName),
                .number(quantity),
                .percent(probability),
            ],
            links: [0 : Destination(module: .item, entryID: itemID)]
        )
    }
}

/// Queries and table helpers for `DB_ItmtoGid`.
enum GuildQuestQueries {
    static let rewardColumns: [DetailColumn] = [
        .name("Item", title: String(localized: "Item", table: "Dex"), width: 220),
        .number("Qty", title: String(localized: "Quantity", table: "Dex")),
        .number("Pct", title: String(localized: "Probability", table: "Dex"), width: 64),
    ]

    /// All 24 monsters with Guild Quest rewards, in `Mon_ID` order.
    static func allMonsters(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [GuildQuestMonster] {
        try await database.fetch(GuildQuestMonster.self, """
            SELECT DISTINCT A.Mon_ID, B.\(language.column("Mon_Name_")) AS Mon_Name
            FROM DB_ItmtoGid AS A
            JOIN ID_Mon_Name AS B ON A.Mon_ID = B.Mon_ID
            ORDER BY A.Mon_ID
            """)
    }

    static func findMonster(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> GuildQuestMonster? {
        try await database.fetchFirst(GuildQuestMonster.self, """
            SELECT DISTINCT A.Mon_ID, B.\(language.column("Mon_Name_")) AS Mon_Name
            FROM DB_ItmtoGid AS A
            JOIN ID_Mon_Name AS B ON A.Mon_ID = B.Mon_ID
            WHERE A.Mon_ID = ?
            """, [SQLValue(id)])
    }

    static func rewards(for monsterID: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [GuildQuestReward] {
        try await database.fetch(GuildQuestReward.self, """
            SELECT A.ID, A.Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, A.Qty, A.Pct, A.Rank, A.Type
            FROM DB_ItmtoGid AS A
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.Mon_ID = ?
            ORDER BY A.ID
            """, [SQLValue(monsterID)])
    }

    static func rows(
        of rewards: [GuildQuestReward],
        rank: GuildQuestRank,
        type: GuildQuestRewardType,
        searchText: String = ""
    ) -> [DetailRow] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return rewards
            .filter {
                $0.rank == rank.rawValue
                    && $0.type == type.rawValue
                    && (query.isEmpty || $0.itemName.localizedStandardContains(query))
            }
            .enumerated()
            .map { $1.detailRow(index: $0) }
    }
}
