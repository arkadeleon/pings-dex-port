//
//  QuestDetail.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation

/// The quest detail panels: stats, objective, monster slots (targets and intruders), and rewards.
enum QuestDetail {
    static let sections: [DetailSectionSpec] = [
        DetailSectionSpec(id: "Monsters", title: String(localized: "Monster", table: "Dex"), columns: [
            .name("Monster", title: String(localized: "Monster", table: "Dex"), width: 200),
            .text("Role", title: String(localized: "Role"), width: 100),
        ], autosaveName: "QuestDetail.monsters"),
        DetailSectionSpec(id: "Rewards", title: String(localized: "Quest Rewards"), columns: [
            .name("Item", title: String(localized: "Item", table: "Dex"), width: 200),
            .number("Qty", title: String(localized: "Quantity", table: "Dex")),
            .number("Pct", title: String(localized: "Probability", table: "Dex"), width: 64),
        ], autosaveName: "QuestDetail.rewards"),
    ]

    static func load(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let quest = try await QuestQuery.find(id, in: database, language: language) else {
            return nil
        }

        var detail = EntryDetail(
            iconName: quest.typeIconName,
            title: quest.name,
            badges: [quest.level, quest.type, quest.key].filter { !$0.isEmpty },
            stats: [
                (String(localized: "Location", table: "Dex"), quest.location),
                (String(localized: "Time", table: "Dex"), String(localized: "\(quest.timeLimit) min")),
                (String(localized: "Reward", table: "Dex"), NumberText.dashForZero(quest.reward)),
                ("HRP", NumberText.dashForZero(quest.hunterRankPoints)),
            ],
            text: quest.goal
        )
        if quest.locationID > 0 {
            detail.statLinks[0] = Destination(module: .location, entryID: quest.locationID)
        }
        detail.rows["Monsters"] = try await monsterRows(quest, in: database, language: language)
        detail.rows["Rewards"] = try await rewardRows(quest.id, in: database, language: language)
        return detail
    }

    private static func monsterRows(
        _ quest: Quest,
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [DetailRow] {
        let ids = Set(quest.monsterIDs.filter { $0 >= 0 })
        guard !ids.isEmpty else { return [] }

        let idList = ids.sorted().map(String.init).joined(separator: ", ")
        var names: [Int : String] = [:]
        for row in try await database.rows(
            "SELECT Mon_ID, \(language.column("Mon_Name_")) AS Mon_Name FROM ID_Mon_Name WHERE Mon_ID IN (\(idList))"
        ) {
            names[try row.int("Mon_ID")] = try row.string("Mon_Name")
        }

        var rows: [DetailRow] = []
        for (slot, id) in quest.monsterIDs.enumerated() where id >= 0 {
            let role = slot < QuestQuery.targetSlotCount
                ? String(localized: "Target", table: "Dex")
                : String(localized: "Intruder", table: "Dex")
            var row = DetailRow(
                index: rows.count,
                values: [
                    .icon(String(format: "Mon_S_%03d", id), names[id] ?? ""),
                    .text(role),
                ]
            )
            if id >= MonsterQuery.firstListedID {
                row.links = [0: Destination(module: .monster, entryID: id)]
            }
            rows.append(row)
        }
        return rows
    }

    private static func rewardRows(
        _ questID: Int,
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [DetailRow] {
        try await database.rows("""
            SELECT A.Itm_ID, I.Icon, I.Color, B.\(language.column("Itm_Name_")) AS Itm_Name, A.Qty, A.Pct
            FROM DB_ItmtoQst AS A
            JOIN DB_Itm AS I ON A.Itm_ID = I.Itm_ID
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.Qst_ID = ?
            ORDER BY A.ID
            """, [SQLValue(questID)]).enumerated().map { index, row throws(DatabaseError) in
            let itemID = try row.int("Itm_ID")
            let icon = ItemQuery.iconName(icon: try row.int("Icon"), color: try row.int("Color"))
            return DetailRow(
                index: index,
                values: [
                    .icon(icon, try row.string("Itm_Name")),
                    .number(try row.int("Qty")),
                    .percent(try row.double("Pct")),
                ],
                links: [0: Destination(module: .item, entryID: itemID)]
            )
        }
    }
}
