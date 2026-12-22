//
//  Quest.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation

/// A quest from `DB_Qst` with its level, key status, type, location, goal, and 11 monster slots.
struct Quest: RowDecodable, Hashable, Sendable {
    let id: Int
    let levelID: Int
    let level: String
    let keyID: Int
    let key: String
    let typeID: Int
    let type: String
    let name: String
    let locationID: Int
    let location: String
    /// Time limit in minutes.
    let timeLimit: Int
    let goal: String
    let reward: Int
    let hunterRankPoints: Int
    /// `Mon1_ID`…`Mon11_ID`: −1 is empty, 0 is "Deliver", slots 0..<5 are targets, slots 5..<11 are intruders.
    let monsterIDs: [Int]
    /// Localized monster names corresponding to `monsterIDs`, populated by `QuestQuery.all(in:language:)`.
    var monsterNames: [String?] = []

    var typeIconName: String {
        "QstType_\(typeID)"
    }

    var isKeyOrUrgent: Bool {
        keyID == 1 || keyID == 2
    }

    var keySortOrder: Int {
        keyID > 0 ? keyID : 3
    }

    func matches(_ search: (String) -> Bool) -> Bool {
        search(name) || search(goal)
    }

    func monsterIconName(_ index: Int) -> String? {
        let id = monsterIDs[index]
        return id < 0 ? nil : String(format: "Mon_S_%03d", id)
    }

    func monsterName(_ index: Int) -> String? {
        monsterNames.indices.contains(index) ? monsterNames[index] : nil
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Qst_ID")
        levelID = try row.int("Qst_Lv_ID")
        level = try row.string("Qst_Lv")
        keyID = try row.int("Qst_Key_ID")
        key = try row.optionalString("Qst_Key") ?? ""
        typeID = try row.int("Qst_Type_ID")
        type = try row.string("Qst_Type")
        name = try row.string("Qst_Name")
        locationID = try row.int("Loc_ID")
        location = try row.string("Loc_Name")
        timeLimit = try row.int("Time")
        goal = try row.string("Qst_Goal")
        reward = try row.int("Reward")
        hunterRankPoints = try row.int("HRP")
        var monsterIDs: [Int] = []
        monsterIDs.reserveCapacity(11)
        for slot in 1...11 {
            monsterIDs.append(try row.int("Mon\(slot)_ID"))
        }
        self.monsterIDs = monsterIDs
    }
}

/// Queries for `DB_Qst`.
enum QuestQuery {
    static let targetSlotCount = 5

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Quest] {
        var quests = try await database.fetch(Quest.self, select(language) + " ORDER BY A.Qst_ID")
        var names: [Int : String] = [:]
        for row in try await database.rows(
            "SELECT Mon_ID, \(language.column("Mon_Name_")) AS Mon_Name FROM ID_Mon_Name WHERE Mon_ID >= 0"
        ) {
            names[try row.int("Mon_ID")] = try row.string("Mon_Name")
        }
        for index in quests.indices {
            quests[index].monsterNames = quests[index].monsterIDs.map { $0 < 0 ? nil : names[$0] }
        }
        return quests
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Quest? {
        try await database.fetchFirst(Quest.self, select(language) + " WHERE A.Qst_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        func col(_ prefix: String) -> String { language.column(prefix) }
        return """
        SELECT A.Qst_ID, A.Qst_Lv_ID, B.\(col("Qst_Lv_")) AS Qst_Lv,
               A.Qst_Key_ID, D.\(col("Qst_Key_")) AS Qst_Key,
               A.Qst_Type_ID, E.\(col("Qst_Type_")) AS Qst_Type,
               C.\(col("Qst_Name_")) AS Qst_Name,
               A.Loc_ID, F.\(col("Loc_Name_")) AS Loc_Name,
               A.Time, G.\(col("Qst_Goal_")) AS Qst_Goal, A.Reward, A.HRP,
               A.Mon1_ID, A.Mon2_ID, A.Mon3_ID, A.Mon4_ID, A.Mon5_ID,
               A.Mon6_ID, A.Mon7_ID, A.Mon8_ID, A.Mon9_ID, A.Mon10_ID, A.Mon11_ID
        FROM DB_Qst AS A
        JOIN ID_Qst_Lv AS B ON A.Qst_Lv_ID = B.Qst_Lv_ID
        JOIN ID_Qst_Name AS C ON A.Qst_ID = C.Qst_ID
        JOIN ID_Qst_Key AS D ON A.Qst_Key_ID = D.Qst_Key_ID
        JOIN ID_Qst_Type AS E ON A.Qst_Type_ID = E.Qst_Type_ID
        JOIN ID_Loc_Name AS F ON A.Loc_ID = F.Loc_ID
        JOIN ID_Qst_Goal AS G ON A.Qst_ID = G.Qst_ID
        """
    }
}
