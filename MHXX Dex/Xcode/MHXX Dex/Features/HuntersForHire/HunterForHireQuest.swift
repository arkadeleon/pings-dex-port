//
//  HunterForHireQuest.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/21.
//

import DexAppKit
import Foundation

/// A Hunters for Hire quest from form `s`'s query: `DB_Hfh` with its level, name and location,
/// in `Hfh_ID` order.
struct HunterForHireQuest: RowDecodable, Hashable, Sendable {
    let id: Int
    /// `Qst_Lv_ID` 23–33, the hub's levels.
    let levelID: Int
    let level: String
    let name: String
    let locationID: Int
    let location: String
    /// 0–1.
    let success: Double
    let bigSuccess: Double
    let fee: Int
    /// The additional fee.
    let feeMargin: Int
    /// `Mon1_ID`, `Mon2_ID`: 0 is "Deliver", −1 empty.
    let monsterIDs: [Int]
    /// Localized monster names corresponding to `monsterIDs`, populated by `all(in:language:)`.
    var monsterNames: [String?] = []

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
        monsterIDs = [try row.int("Mon1_ID"), try row.int("Mon2_ID")]
    }

    func monsterIconName(_ index: Int) -> String? {
        monsterIDs[index] < 0 ? nil : String(format: "Mon_S_%03d", monsterIDs[index])
    }

    func monsterName(_ index: Int) -> String? {
        monsterNames.indices.contains(index) ? monsterNames[index] : nil
    }

    /// Form `s`'s list with every combo off and no search; `HunterForHireFilters` applies them
    /// in memory.
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [HunterForHireQuest] {
        var quests = try await database.fetch(HunterForHireQuest.self, select(language) + " WHERE A.Hfh_ID > 0 ORDER BY A.Hfh_ID")
        var names: [Int : String] = [:]
        for row in try await database.rows("SELECT Mon_ID, \(language.column("Mon_Name_")) AS Mon_Name FROM ID_Mon_Name") {
            names[try row.int("Mon_ID")] = try row.string("Mon_Name")
        }
        for index in quests.indices {
            quests[index].monsterNames = quests[index].monsterIDs.map { $0 < 0 ? nil : names[$0] }
        }
        return quests
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> HunterForHireQuest? {
        try await database.fetchFirst(HunterForHireQuest.self, select(language) + " WHERE A.Hfh_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.Hfh_ID, A.Lv_ID, B.\(language.column("Qst_Lv_")) AS Lv_Name, C.\(language.column("Hfh_Name_")) AS Hfh_Name,
               A.Loc_ID, D.\(language.column("Loc_Name_")) AS Loc_Name, Succ, BigSucc, Fee, FeeMargin, Mon1_ID, Mon2_ID
        FROM DB_Hfh AS A
        JOIN ID_Qst_Lv AS B ON A.Lv_ID = B.Qst_Lv_ID
        JOIN ID_Hfh_Name AS C ON A.Hfh_ID = C.Hfh_ID
        JOIN ID_Loc_Name AS D ON A.Loc_ID = D.Loc_ID
        """
    }

    // MARK: Detail

    /// Form `s`'s reward grids, `DB_ItmtoHfh.Type` A–C, with its group box titles.
    static let rewardLines: [(type: String, title: String)] = [
        ("A", "A - " + String(localized: "LocationReward", table: "Dex")),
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

    /// The quest's odds and fees, its monsters, and form `s`'s three reward queries.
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
        if let locationID = Location.listedID(for: quest.locationID) {
            detail.statLinks[0] = Destination(module: .location, entryID: locationID)
        }

        let ids = quest.monsterIDs.filter { $0 >= 0 }
        var names: [Int : String] = [:]
        if !ids.isEmpty {
            for row in try await database.rows(
                "SELECT Mon_ID, \(language.column("Mon_Name_")) AS Mon_Name FROM ID_Mon_Name WHERE Mon_ID IN (\(Set(ids).sorted().map(String.init).joined(separator: ", ")))"
            ) {
                names[try row.int("Mon_ID")] = try row.string("Mon_Name")
            }
        }
        detail.rows["Monsters"] = ids.enumerated().map { index, id in
            DetailRow(
                index: index,
                values: [.icon(String(format: "Mon_S_%03d", id), names[id] ?? "")],
                links: (1...Monster.lastListedID).contains(id) ? [0: Destination(module: .monster, entryID: id)] : [:]
            )
        }
        for line in rewardLines {
            detail.rows["Reward\(line.type)"] = try await database.rows("""
                SELECT A.Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, Qty, Pct
                FROM DB_ItmtoHfh AS A JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
                WHERE A.Hfh_ID = ? AND A.Type = ? ORDER BY A.ID
                """, [SQLValue(id), SQLValue(stringLiteral: line.type)]).enumerated().map { index, row throws(DatabaseError) in
                let itemID = try row.int("Itm_ID")
                return DetailRow(
                    index: index,
                    values: [.icon(String(format: "Itm_%04d", itemID), try row.string("Itm_Name")), .number(try row.int("Qty")), .percent(try row.double("Pct"))],
                    links: [0: Destination(module: .item, entryID: itemID)]
                )
            }
        }
        return detail
    }
}

/// Form `s`'s three checkbox + combo pairs, with the meaning of its method `ᜂ`'s clauses.
@MainActor
final class HunterForHireFilters {
    /// `ID_Qst_Lv` 5–7 (the hub's Low, High and G levels), each a `Lv_ID` range.
    let level = FilterGroup(title: String(localized: "Level", table: "Dex"), kind: .popUp, options: [], sortsByName: false)
    /// Locations 1–15: `AND Loc_ID = n`.
    let location = FilterGroup(title: String(localized: "Location", table: "Dex"), kind: .popUp, options: [], sortsByName: true)
    /// "Deliver" (0), "Minions" (−1, either monster 1–36) and the large monsters 37–130,
    /// matched against both monsters, as form `c`'s monster combo.
    let monster = FilterGroup(title: String(localized: "Monster", table: "Dex"), kind: .popUp, options: [], sortsByName: true)

    var groups: [FilterGroup] {
        [level, location, monster]
    }

    nonisolated static let levelRanges: [Int : ClosedRange<Int>] = [5: 23...25, 6: 26...29, 7: 30...33]

    func matches(_ quest: HunterForHireQuest) -> Bool {
        level.selection.allSatisfy { Self.levelRanges[$0]?.contains(quest.levelID) ?? false }
            && location.matches(quest.locationID)
            && monster.selection.allSatisfy { id in
                id == QuestFilters.minions
                    ? quest.monsterIDs.contains { (1...QuestFilters.lastSmallMonsterID).contains($0) }
                    : quest.monsterIDs.contains(id)
            }
    }

    func setOptions(levels: [FilterGroup.Option], locations: [FilterGroup.Option], monsters: [FilterGroup.Option]) {
        level.options = levels
        location.options = locations
        monster.options = monsters
    }

    nonisolated static func options(in database: Database, language: GameLanguage) async throws(DatabaseError) -> (levels: [FilterGroup.Option], locations: [FilterGroup.Option]) {
        func options(_ sql: String) async throws(DatabaseError) -> [FilterGroup.Option] {
            try await database.rows(sql).map { row throws(DatabaseError) in FilterGroup.Option(value: try row.int("ID"), title: try row.string("Name")) }
        }
        return (
            try await options("SELECT Qst_Lv_ID AS ID, \(language.column("Qst_Lv_")) AS Name FROM ID_Qst_Lv WHERE Qst_Lv_ID BETWEEN 5 AND 7 ORDER BY 1"),
            try await options("SELECT Loc_ID AS ID, \(language.column("Loc_Name_")) AS Name FROM ID_Loc_Name WHERE Loc_ID BETWEEN 1 AND 15 ORDER BY 1")
        )
    }
}
