//
//  QuestDetail.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/17.
//

import DexAppKit
import Foundation

/// The quest detail, form `c`'s panels: the quest's stats, its objectives, the monster slots,
/// and the four reward tables A–D.
nonisolated enum QuestDetail {
    /// A reward table, `DB_ItmtoQst.Type`, in the exe's order.
    enum RewardLine: String, CaseIterable {
        case a = "A"
        case b = "B"
        case c = "C"
        case d = "D"

        /// The exe's group box titles, such as "A - Main Quest Reward Line 1".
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

    static let sections: [DetailSectionSpec] = [
        DetailSectionSpec(id: "Objectives", title: String(localized: "Objective", table: "Dex"), columns: [
            .text("Quest", title: String(localized: "Quest", table: "Dex"), width: 90),
            .name("Objective", title: String(localized: "Objective", table: "Dex"), width: 240),
            .number("Reward", title: String(localized: "Reward", table: "Dex"), width: 64),
            .number("HRP", title: "HRP", width: 50),
        ], autosaveName: "QuestDetail.objectives"),
        DetailSectionSpec(id: "Monsters", title: String(localized: "Monster", table: "Dex"), columns: [
            .name("Monster", title: String(localized: "Monster", table: "Dex"), width: 200),
            .text("Role", title: String(localized: "Role"), width: 100),
        ], autosaveName: "QuestDetail.monsters"),
    ] + RewardLine.allCases.map { line in
        DetailSectionSpec(id: "Reward\(line.rawValue)", title: line.title, columns: [
            .name("Item", title: String(localized: "Item", table: "Dex"), width: 200),
            .number("Qty", title: String(localized: "Quantity", table: "Dex")),
            .number("Pct", title: String(localized: "Probability", table: "Dex"), width: 64),
        ], autosaveName: "QuestDetail.reward\(line.rawValue)")
    }

    static func load(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let quest = try await Quest.find(id, in: database, language: language) else { return nil }
        var detail = EntryDetail(iconName: quest.boardIconName, title: quest.name)
        detail.badges = [quest.level, quest.type, quest.key].filter { !$0.isEmpty }
        if quest.isTalk {
            detail.badges.append(String(localized: "Starts from a Conversation"))
        }
        // The exe's number format `#,##0;-#,##0;-` shows a free quest's fee as "-".
        detail.stats = [
            (String(localized: "Location", table: "Dex"), quest.location),
            (String(localized: "Time", table: "Dex"), String(localized: "\(quest.timeLimit) min")),
            (String(localized: "ContractFee", table: "Dex"), NumberText.dashForZero(quest.fee)),
        ]
        // The exe's location cell opens form `z`; a day or night variant opens its location.
        if let locationID = Location.listedID(for: quest.locationID) {
            detail.statLinks[0] = Destination(module: .location, entryID: locationID)
        }

        // A quest without a subquest has a localized "None" goal and no subquest rewards.
        var objectives = [DetailRow(index: 0, values: [
            .text(String(localized: "Main Quest")), .text(quest.goal), .dashedNumber(quest.reward), .dashedNumber(quest.hunterRankPoints),
        ])]
        if quest.subReward != 0 || quest.subHunterRankPoints != 0 {
            objectives.append(DetailRow(index: 1, values: [
                .text(String(localized: "Subquest")), .text(quest.subGoal), .dashedNumber(quest.subReward), .dashedNumber(quest.subHunterRankPoints),
            ]))
        }
        detail.rows["Objectives"] = objectives
        detail.rows["Monsters"] = try await monsterRows(quest, in: database, language: language)
        for line in RewardLine.allCases {
            detail.rows["Reward\(line.rawValue)"] = try await rewardRows(quest.id, line, in: database, language: language)
        }
        return detail
    }

    /// The filled slots: monsters 1–5, then intruders 6–8. "Deliver" (0) and "Unstable" (130)
    /// aren't monsters, so as in the exe, only 1–129 open the monster.
    private static func monsterRows(_ quest: Quest, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [DetailRow] {
        let ids = Set(quest.monsterIDs.filter { $0 >= 0 })
        guard !ids.isEmpty else { return [] }
        var names: [Int: String] = [:]
        for row in try await database.rows(
            "SELECT Mon_ID, \(language.column("Mon_Name_")) AS Mon_Name FROM ID_Mon_Name WHERE Mon_ID IN (\(ids.sorted().map(String.init).joined(separator: ", ")))"
        ) {
            names[try row.int("Mon_ID")] = try row.string("Mon_Name")
        }
        var rows: [DetailRow] = []
        for (slot, id) in quest.monsterIDs.enumerated() where id >= 0 {
            var row = DetailRow(index: rows.count, values: [
                .icon(String(format: "Mon_S_%03d", id), names[id] ?? ""),
                .text(slot < 5 ? String(localized: "Monster", table: "Dex") : String(localized: "Intruder", table: "Dex")),
            ])
            if (1...Monster.lastListedID).contains(id) {
                row.links = [0: Destination(module: .monster, entryID: id)]
            }
            rows.append(row)
        }
        return rows
    }

    /// One of the exe's four reward queries, as a JOIN.
    private static func rewardRows(_ questID: Int, _ line: RewardLine, in database: Database, language: GameLanguage) async throws(DatabaseError) -> [DetailRow] {
        try await database.rows("""
            SELECT A.Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, Qty, Pct
            FROM DB_ItmtoQst AS A
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.Qst_ID = ? AND A.Type = ? ORDER BY A.ID
            """, [SQLValue(questID), SQLValue(stringLiteral: line.rawValue)]).enumerated().map { index, row throws(DatabaseError) in
            let itemID = try row.int("Itm_ID")
            return DetailRow(
                index: index,
                values: [.icon(String(format: "Itm_%04d", itemID), try row.string("Itm_Name")), .number(try row.int("Qty")), .percent(try row.double("Pct"))],
                links: [0: Destination(module: .item, entryID: itemID)]
            )
        }
    }
}
