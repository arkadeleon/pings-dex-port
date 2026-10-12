//
//  Quest.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/12.
//

import Foundation

/// A quest from `DB_Qst`, with the names the Windows app's quest form (`c`) joins in.
nonisolated struct Quest: RowDecodable, Identifiable, Hashable {
    let id: Int
    /// The quest-board icon (`QstIcon_n`, 1–7).
    let icon: Int
    /// Whether the quest starts from a conversation (`QstTalk`, icon `QstIcon_8`).
    let isTalk: Bool
    let levelID: Int
    let level: String
    let typeID: Int
    let type: String
    let name: String
    /// "Key" or "Urg.", or `nil`.
    let key: String?
    let keyID: Int
    let locationID: Int
    let location: String
    /// Minutes.
    let timeLimit: Int
    let fee: Int
    let goal: String
    let reward: Int
    let hunterRankPoints: Int
    /// The subquest's goal, or `nil` if there is no subquest.
    let subGoal: String?
    let subReward: Int
    let subHunterRankPoints: Int
    /// `Mon1_ID`…`Mon8_ID`, including −1 and 0 placeholders.
    let monsterIDs: [Int]

    var iconName: String {
        "QstIcon_\(icon)"
    }

    init(row: Row) throws(DatabaseError) {
        func text(_ column: String) throws(DatabaseError) -> String? {
            guard let value = try row.optionalString(column), !value.isEmpty, value != "---" else {
                return nil
            }
            return value
        }
        id = try row.int("Qst_ID")
        icon = try row.int("QstIcon")
        isTalk = try row.int("QstTalk") == 1
        levelID = try row.int("Qst_Lv_ID")
        level = try row.string("Qst_Lv")
        typeID = try row.int("Qst_Type_ID")
        type = try row.string("Qst_Type")
        name = try row.string("Qst_Name")
        key = try text("Qst_Key")
        keyID = try row.int("Qst_Key_ID")
        locationID = try row.int("Loc_ID")
        location = try row.string("Loc_Name")
        timeLimit = try row.int("Time")
        fee = try row.int("Fee")
        goal = try row.string("Qst_Goal")
        reward = try row.int("Reward")
        hunterRankPoints = try row.int("HRP")
        subReward = try row.int("Reward2")
        subHunterRankPoints = try row.int("HRP2")
        // Quests without a subquest have no rewards for it and a localized "None" goal.
        subGoal = subReward == 0 && subHunterRankPoints == 0 ? nil : try text("Qst_Goal2")
        var monsters: [Int] = []
        for n in 1...8 {
            monsters.append(try row.int("Mon\(n)_ID"))
        }
        monsterIDs = monsters
    }

    /// Mirrors the Windows app's quest query, unfiltered (`QuestFilter` applies its WHERE clauses).
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Quest] {
        try await database.query(select(language) + " WHERE A.Qst_ID > 0 ORDER BY A.Qst_ID")
    }

    static func find(_ id: Quest.ID, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Quest? {
        try await database.queryFirst(select(language) + " WHERE A.Qst_ID = ?", [SQLValue(id)])
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.Qst_ID, QstIcon, QstTalk, A.Qst_Lv_ID, B.\(language.column(prefix: "Qst_Lv_")) AS Qst_Lv,
               A.Qst_Type_ID, E.\(language.column(prefix: "Qst_Type_")) AS Qst_Type,
               C.\(language.column(prefix: "Qst_Name_")) AS Qst_Name, A.Qst_Key_ID, D.\(language.column(prefix: "Qst_Key_")) AS Qst_Key,
               A.Loc_ID, F.\(language.column(prefix: "Loc_Name_")) AS Loc_Name, Time, Fee,
               G.\(language.column(prefix: "Qst_Goal_")) AS Qst_Goal, Reward, HRP,
               H.\(language.column(prefix: "Qst_Goal2_")) AS Qst_Goal2, Reward2, HRP2,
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

/// The Windows app's quest filters, applied in memory with the same meaning as its WHERE clauses.
nonisolated struct QuestFilter: Hashable, Sendable {
    /// Quest-board icons to show (unchecked icons add `QstIcon <> n`).
    var icons = Set(1...7)
    /// Only quests that start from a conversation (`QstTalk = 1`).
    var talkOnly = false
    /// Only key and urgent quests (`Qst_Key_ID = 1 OR 2`).
    var keyOnly = false
    /// A level group, `ID_Qst_Lv` 1–12 (e.g. 2 = "Village Low"), or `nil` for all.
    var levelGroup: Int?
    /// `ID_Qst_Type`, or `nil` for all.
    var typeID: Int?
    /// `ID_Loc_Name` 1–27, or `nil` for all. 1–4 also match their day and night variants.
    var locationID: Int?
    /// A monster ID, `QuestFilter.smallMonsters`, or `nil` for all.
    var monsterID: Int?

    /// The Windows app's "small monsters" choice (−1): any of the first five monsters is a small one.
    static let smallMonsters = -1
    /// The highest small-monster ID (`ᜈ.᜖` in the Windows app).
    static let lastSmallMonsterID = 36

    var isActive: Bool {
        self != QuestFilter()
    }

    /// Level group → the `Qst_Lv_ID` range it covers.
    static let levelRanges: [Int: ClosedRange<Int>] = [
        1: 13...22, 2: 13...18, 3: 19...22,
        4: 23...34, 5: 23...25, 6: 26...29, 7: 30...33, 8: 34...34,
        9: 35...45, 10: 35...37, 11: 38...41, 12: 42...45,
    ]

    /// Locations 1–4 stand for both of their day/night variants.
    static let locationRanges: [Int: ClosedRange<Int>] = [
        1: 28...29, 2: 30...31, 3: 32...33, 4: 34...35,
    ]

    func matches(_ quest: Quest) -> Bool {
        guard icons.contains(quest.icon) else {
            return false
        }
        if talkOnly && !quest.isTalk {
            return false
        }
        if keyOnly && quest.keyID != 1 && quest.keyID != 2 {
            return false
        }
        if let levelGroup, let range = Self.levelRanges[levelGroup], !range.contains(quest.levelID) {
            return false
        }
        if let typeID, quest.typeID != typeID {
            return false
        }
        if let locationID {
            let range = Self.locationRanges[locationID] ?? locationID...locationID
            if !range.contains(quest.locationID) {
                return false
            }
        }
        if let monsterID {
            if monsterID == Self.smallMonsters {
                if !quest.monsterIDs.prefix(5).contains(where: { (1...Self.lastSmallMonsterID).contains($0) }) {
                    return false
                }
            } else if !quest.monsterIDs.contains(monsterID) {
                return false
            }
        }
        return true
    }
}
