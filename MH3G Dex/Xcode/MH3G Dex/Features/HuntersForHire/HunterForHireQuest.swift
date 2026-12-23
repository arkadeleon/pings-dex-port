//
//  HunterForHireQuest.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation

/// A Hunters for Hire quest from `DB_Hfh` with its level, name, and location, in `Hfh_ID` order.
struct HunterForHireQuest: RowDecodable, Hashable, Sendable {
    let id: Int
    /// `Qst_Lv_ID` 21–27 (`P 1★`–`P 7★`).
    let levelID: Int
    let level: String
    let name: String
    let locationID: Int
    let location: String
    /// 0–1.
    let success: Double
    let bigSuccess: Double
    let fee: Int
    /// Additional contract fee per extra hunter.
    let feeMargin: Int
    /// `Mon_ID`: `0` is N/A (gathering/deliver), `1…68` is a monster.
    let monsterID: Int
    /// Localized monster name corresponding to `monsterID`, populated by `HunterForHireQueries.all(in:language:)`.
    var monsterName: String?

    var monsterIconName: String? {
        monsterID < 0 ? nil : String(format: "Mon_S_%02d", monsterID)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Hfh_ID")
        levelID = try row.int("Lv_ID")
        level = try row.string("Lv_Name")
        name = try row.string("Hfh_Name")
        locationID = try row.int("Loc_ID")
        location = try row.string("Loc_Name")
        success = try row.double("Succ")
        bigSuccess = try row.double("BigSucc")
        fee = try row.int("Fee")
        feeMargin = try row.int("FeeMargin")
        monsterID = try row.int("Mon_ID")
    }
}

enum HunterForHireQueries {
    /// `DB_ItmtoHfh.Type`: A is Base Reward, B is Success Reward, C is Big Success Reward.
    static let rewardLines: [(type: String, title: String)] = [
        ("A", "A - " + String(localized: "BaseReward", table: "Dex")),
        ("B", "B - " + String(localized: "SuccessReward", table: "Dex")),
        ("C", "C - " + String(localized: "BigSuccessReward", table: "Dex")),
    ]

    static let sections: [DetailSectionSpec] = [
        DetailSectionSpec(id: "Monsters", title: String(localized: "Monster", table: "Dex"), columns: [
            .name("Monster", title: String(localized: "Monster", table: "Dex"), width: 200),
        ], autosaveName: "HuntersForHireDetail.monsters"),
    ] + rewardLines.map { line in
        DetailSectionSpec(id: "Reward\(line.type)", title: line.title, columns: [
            .name("Item", title: String(localized: "Item", table: "Dex"), width: 200),
            .number("Qty", title: String(localized: "Quantity", table: "Dex")),
            .number("Pct", title: String(localized: "Probability", table: "Dex"), width: 64),
        ], autosaveName: "HuntersForHireDetail.reward\(line.type)")
    }

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [HunterForHireQuest] {
        var quests = try await database.fetch(HunterForHireQuest.self, select(language) + " WHERE A.Hfh_ID > 0 ORDER BY A.Hfh_ID")
        var names: [Int : String] = [:]
        for row in try await database.rows("SELECT Mon_ID, \(language.column("Mon_Name_")) AS Mon_Name FROM ID_Mon_Name") {
            names[try row.int("Mon_ID")] = try row.string("Mon_Name")
        }
        for index in quests.indices {
            let monsterID = quests[index].monsterID
            quests[index].monsterName = monsterID < 0 ? nil : names[monsterID]
        }
        return quests
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> HunterForHireQuest? {
        try await database.fetchFirst(HunterForHireQuest.self, select(language) + " WHERE A.Hfh_ID = ?", [SQLValue(id)])
    }

    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let quest = try await find(id, in: database, language: language) else { return nil }
        var detail = EntryDetail(title: quest.name)
        detail.badges = [quest.level]
        detail.stats = [
            (String(localized: "Location", table: "Dex"), quest.location),
            (String(localized: "SuccessPercent", table: "Dex"), NumberText.percentOrDash(quest.success)),
            (String(localized: "BigSuccessPercent", table: "Dex"), NumberText.percentOrDash(quest.bigSuccess)),
            (String(localized: "ContractFee", table: "Dex"), quest.fee.formatted()),
            (String(localized: "AdditionalContractFee", table: "Dex"), quest.feeMargin.formatted()),
        ]
        if (1...Location.lastListedID).contains(quest.locationID) {
            detail.statLinks[0] = Destination(module: .location, entryID: quest.locationID)
        }

        if quest.monsterID >= 0 {
            let monsterName: String
            if let row = try await database.rows(
                "SELECT \(language.column("Mon_Name_")) AS Mon_Name FROM ID_Mon_Name WHERE Mon_ID = ?",
                [SQLValue(quest.monsterID)]
            ).first {
                monsterName = try row.string("Mon_Name")
            } else {
                monsterName = ""
            }
            detail.rows["Monsters"] = [
                DetailRow(
                    index: 0,
                    values: [.icon(String(format: "Mon_S_%02d", quest.monsterID), monsterName)],
                    links: (1...Monster.lastListedID).contains(quest.monsterID)
                        ? [0 : Destination(module: .monster, entryID: quest.monsterID)]
                        : [:]
                ),
            ]
        } else {
            detail.rows["Monsters"] = []
        }

        for line in rewardLines {
            detail.rows["Reward\(line.type)"] = try await database.rows("""
                SELECT CAST(A.Itm_ID AS INTEGER) AS Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, Qty, Pct
                FROM DB_ItmtoHfh AS A
                JOIN ID_Itm_Name AS B ON CAST(A.Itm_ID AS INTEGER) = B.Itm_ID
                WHERE A.Hfh_ID = ? AND A.Type = ? ORDER BY A.ID
                """, [SQLValue(id), SQLValue(stringLiteral: line.type)]).enumerated().map { index, row throws(DatabaseError) in
                let itemID = try row.int("Itm_ID")
                return DetailRow(
                    index: index,
                    values: [
                        .icon(String(format: "Itm_%04d", itemID), try row.string("Itm_Name")),
                        .number(try row.int("Qty")),
                        .percent(try row.double("Pct")),
                    ],
                    links: [0 : Destination(module: .item, entryID: itemID)]
                )
            }
        }
        return detail
    }

    static func filterOptions(
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> (levels: [FilterGroup.Option], locations: [FilterGroup.Option]) {
        func options(_ sql: String) async throws(DatabaseError) -> [FilterGroup.Option] {
            try await database.rows(sql).map { row throws(DatabaseError) in
                FilterGroup.Option(value: try row.int("ID"), title: try row.string("Name"))
            }
        }
        let levels = try await options(
            "SELECT Qst_Lv_ID AS ID, \(language.column("Qst_Lv_")) AS Name FROM ID_Qst_Lv WHERE Qst_Lv_ID BETWEEN 5 AND 7 ORDER BY 1"
        )
        let locations = try await options("""
            SELECT DISTINCT A.Loc_ID AS ID, B.\(language.column("Loc_Name_")) AS Name
            FROM DB_Hfh AS A
            JOIN ID_Loc_Name AS B ON A.Loc_ID = B.Loc_ID
            ORDER BY A.Loc_ID
            """)
        return (levels, locations)
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.Hfh_ID, A.Lv_ID, B.\(language.column("Qst_Lv_")) AS Lv_Name, C.\(language.column("Hfh_Name_")) AS Hfh_Name,
               A.Loc_ID, D.\(language.column("Loc_Name_")) AS Loc_Name, Succ, BigSucc, Fee, FeeMargin, Mon_ID
        FROM DB_Hfh AS A
        JOIN ID_Qst_Lv AS B ON A.Lv_ID = B.Qst_Lv_ID
        JOIN ID_Hfh_Name AS C ON A.Hfh_ID = C.Hfh_ID
        JOIN ID_Loc_Name AS D ON A.Loc_ID = D.Loc_ID
        """
    }
}

/// Level, location, and monster filters for Hunters for Hire quests.
@MainActor
final class HunterForHireFilters {
    let level = FilterGroup(title: String(localized: "Level", table: "Dex"), kind: .popUp, options: [], sortsByName: false)
    let location = FilterGroup(title: String(localized: "Location", table: "Dex"), kind: .popUp, options: [], sortsByName: true)
    let monster = FilterGroup(title: String(localized: "Monster", table: "Dex"), kind: .popUp, options: [], sortsByName: true)

    var groups: [FilterGroup] {
        [level, location, monster]
    }

    func setOptions(levels: [FilterGroup.Option], locations: [FilterGroup.Option], monsters: [FilterGroup.Option]) {
        level.options = levels
        location.options = locations
        monster.options = monsters
    }

    func matches(_ quest: HunterForHireQuest) -> Bool {
        level.selection.allSatisfy { QuestFilterRules.levelRanges[$0]?.contains(quest.levelID) ?? false }
            && location.matches(quest.locationID)
            && monster.selection.allSatisfy { id in
                id == QuestFilterRules.minions
                    ? (1...QuestFilterRules.lastSmallMonsterID).contains(quest.monsterID)
                    : quest.monsterID == id
            }
    }
}
