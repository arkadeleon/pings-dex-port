//
//  Quest.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/17.
//

import DexAppKit
import Foundation

/// A quest from form `c`'s list query: `DB_Qst` with its level, name, key, type, location and
/// goal names, in `Qst_ID` order.
nonisolated struct Quest: RowDecodable, Hashable, Sendable {
    let id: Int
    /// The quest-board icon (`QstIcon_n`, 1–7).
    let boardIcon: Int
    /// Whether the quest starts from a conversation (`QstTalk`, icon `QstIcon_8`).
    let isTalk: Bool
    let levelID: Int
    let level: String
    let typeID: Int
    let type: String
    let name: String
    /// "Key" or "Urg.", or empty.
    let key: String
    let keyID: Int
    let locationID: Int
    let location: String
    /// Minutes.
    let timeLimit: Int
    let fee: Int
    let goal: String
    let reward: Int
    let hunterRankPoints: Int
    /// The subquest's goal, a localized "None" when there is no subquest.
    let subGoal: String
    let subReward: Int
    let subHunterRankPoints: Int
    /// `Mon1_ID`…`Mon8_ID`: −1 is empty, 0 is "Deliver", 130 is "Unstable", and 6–8 are
    /// intruders.
    let monsterIDs: [Int]
    /// Localized monster names corresponding to `monsterIDs`, populated by `all(in:language:)`.
    var monsterNames: [String?] = []

    var boardIconName: String {
        "QstIcon_\(boardIcon)"
    }

    var typeIconName: String {
        "Qst_Type_\(typeID)"
    }

    /// Whether the list's search matches, as form `c`'s `Qst_Name`, `Qst_Goal` or `Qst_Goal2`
    /// `LIKE` does.
    func matches(_ search: (String) -> Bool) -> Bool {
        search(name) || search(goal) || search(subGoal)
    }

    /// The icon of the monster in slot `index`, or `nil` for an empty slot, as the exe's
    /// `Mon_S_000` (Deliver) … `Mon_S_130` (Unstable) or `blank16`.
    func monsterIconName(_ index: Int) -> String? {
        let id = monsterIDs[index]
        return id < 0 ? nil : String(format: "Mon_S_%03d", id)
    }

    /// The localized name of the monster in slot `index`, for VoiceOver and tooltips.
    func monsterName(_ index: Int) -> String? {
        monsterNames.indices.contains(index) ? monsterNames[index] : nil
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Qst_ID")
        boardIcon = try row.int("QstIcon")
        isTalk = try row.int("QstTalk") == 1
        levelID = try row.int("Qst_Lv_ID")
        level = try row.string("Qst_Lv")
        typeID = try row.int("Qst_Type_ID")
        type = try row.string("Qst_Type")
        name = try row.string("Qst_Name")
        key = try row.optionalString("Qst_Key") ?? ""
        keyID = try row.int("Qst_Key_ID")
        locationID = try row.int("Loc_ID")
        location = try row.string("Loc_Name")
        timeLimit = try row.int("Time")
        fee = try row.int("Fee")
        goal = try row.string("Qst_Goal")
        reward = try row.int("Reward")
        hunterRankPoints = try row.int("HRP")
        subGoal = try row.string("Qst_Goal2")
        subReward = try row.int("Reward2")
        subHunterRankPoints = try row.int("HRP2")
        var monsterIDs: [Int] = []
        for n in 1...8 {
            monsterIDs.append(try row.int("Mon\(n)_ID"))
        }
        self.monsterIDs = monsterIDs
    }

    /// Every quest, as form `c`'s query without its filter clauses (`QuestFilters` applies them).
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Quest] {
        var quests = try await database.fetch(Quest.self, select(language) + " WHERE A.Qst_ID > 0 ORDER BY A.Qst_ID")
        var names: [Int: String] = [:]
        for row in try await database.rows("SELECT Mon_ID, \(language.column("Mon_Name_")) AS Mon_Name FROM ID_Mon_Name") {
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
        """
        SELECT A.Qst_ID, QstIcon, QstTalk, A.Qst_Lv_ID, B.\(language.column("Qst_Lv_")) AS Qst_Lv,
               A.Qst_Type_ID, E.\(language.column("Qst_Type_")) AS Qst_Type,
               C.\(language.column("Qst_Name_")) AS Qst_Name, A.Qst_Key_ID, D.\(language.column("Qst_Key_")) AS Qst_Key,
               A.Loc_ID, F.\(language.column("Loc_Name_")) AS Loc_Name, Time, Fee,
               G.\(language.column("Qst_Goal_")) AS Qst_Goal, Reward, HRP,
               H.\(language.column("Qst_Goal2_")) AS Qst_Goal2, Reward2, HRP2,
               Mon1_ID, Mon2_ID, Mon3_ID, Mon4_ID, Mon5_ID, Mon6_ID, Mon7_ID, Mon8_ID
        FROM DB_Qst AS A
        JOIN ID_Qst_Lv AS B ON A.Qst_Lv_ID = B.Qst_Lv_ID
        JOIN ID_Qst_Name AS C ON A.Qst_ID = C.Qst_ID
        JOIN ID_Qst_Key AS D ON A.Qst_Key_ID = D.Qst_Key_ID
        JOIN ID_Qst_Type AS E ON A.Qst_Type_ID = E.Qst_Type_ID
        JOIN ID_Loc_Name AS F ON A.Loc_ID = F.Loc_ID
        JOIN ID_Qst_Goal AS G ON A.Qst_ID = G.Qst_ID
        JOIN ID_Qst_Goal2 AS H ON A.Qst_ID = H.Qst_ID
        """
    }
}
