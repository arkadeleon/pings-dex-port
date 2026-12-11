//
//  Move.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import DexAppKit
import Foundation

/// Move damage category matching `ID_MV_Category.MV_Category_ID` (`1...3`).
enum MoveCategory: Int, CaseIterable, Hashable, Codable, Sendable {
    case physical = 1
    case special = 2
    case status = 3

    var iconName: String {
        "MV_Category_\(rawValue)"
    }
}

/// TM / HM availability filter matching `Form_Dex_MV`'s Gen 1–7 `MV_Gen*LV_ID` clauses.
enum MoveTMHMKind: Int, CaseIterable, Hashable, Sendable {
    case tm = 1
    case hm = 2
    case none = 3

    var title: String {
        switch self {
        case .tm: String(localized: "TM", table: "Dex")
        case .hm: String(localized: "HM", table: "Dex")
        case .none: String(localized: "None")
        }
    }
}

/// One move row from `DB_MV_Basic` joined with localized name, type, category, description, and Gen 1–7 TM/HM tables.
struct Move: Identifiable, Hashable, Sendable {
    let id: Int
    let name: String
    let generation: Int
    let type: PokeType
    let typeName: String
    let category: MoveCategory
    let categoryName: String
    let rangeID: Int
    let power: Int
    let accuracy: Int
    let pp: Int
    let priority: Int
    /// Raw `LV_ID` for Generations 1…7 (`-1` if not a TM/HM in that generation).
    let tmhmLevelIDs: [Int]
    /// Localized TM/HM labels for Generations 1…7 (`""` if none).
    let tmhmLabels: [String]
    let description: String

    var generationTitle: String {
        Bundle.main.localizedString(forKey: "Gen\(generation)", value: nil, table: "Dex")
    }

    var rangeIconName: String {
        "MV_Range_\(rangeID)"
    }

    var isTM: Bool {
        tmhmLevelIDs.contains { (101...200).contains($0) }
    }

    var isHM: Bool {
        tmhmLevelIDs.contains { (201...300).contains($0) }
    }

    var hasNoTMHM: Bool {
        tmhmLevelIDs.allSatisfy { $0 == -1 }
    }

    /// Compact summary of unique TM/HM labels across generations (e.g. `"TM24"` or `"TM03 / TM75"`).
    var tmhmSummary: String {
        var seen: Set<String> = []
        var unique: [String] = []
        for label in tmhmLabels where !label.isEmpty && label != "---" {
            if seen.insert(label).inserted {
                unique.append(label)
            }
        }
        return unique.isEmpty ? "–" : unique.joined(separator: " / ")
    }

    /// Per-generation TM/HM pairs for the detail pane (e.g. `[(1, "TM03"), (7, "TM75")]`).
    var tmhmByGeneration: [(generation: Int, label: String)] {
        tmhmLabels.enumerated().compactMap { index, label in
            guard !label.isEmpty, label != "---" else { return nil }
            return (index + 1, label)
        }
    }

    /// Loads all 728 moves in `language` (falling back to English when a localized cell is empty or `"---"`).
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Move] {
        let l = language.rawValue
        let sql = """
        SELECT
            m.MV_ID,
            m.Gen_ID,
            m.Type_ID,
            m.MV_Category_ID,
            m.MV_Range_ID,
            m.MV_Power,
            m.MV_Accuracy,
            m.MV_PP,
            m.MV_Priority,
            m.MV_Gen1LV_ID, m.MV_Gen2LV_ID, m.MV_Gen3LV_ID, m.MV_Gen4LV_ID,
            m.MV_Gen5LV_ID, m.MV_Gen6LV_ID, m.MV_Gen7LV_ID,
            COALESCE(NULLIF(n.MV_Name_\(l), ''), n.MV_Name_0) AS MV_Name,
            COALESCE(NULLIF(t.ID_Type_\(l), ''), t.ID_Type_0) AS Type_Name,
            COALESCE(NULLIF(c.MV_Category_\(l), ''), c.MV_Category_0) AS Category_Name,
            COALESCE(NULLIF(NULLIF(d.MV_Des_\(l), ''), '---'), d.MV_Des_0) AS MV_Des,
            COALESCE(NULLIF(l1.LV_Name_\(l), ''), l1.LV_Name_0) AS TMHM1,
            COALESCE(NULLIF(l2.LV_Name_\(l), ''), l2.LV_Name_0) AS TMHM2,
            COALESCE(NULLIF(l3.LV_Name_\(l), ''), l3.LV_Name_0) AS TMHM3,
            COALESCE(NULLIF(l4.LV_Name_\(l), ''), l4.LV_Name_0) AS TMHM4,
            COALESCE(NULLIF(l5.LV_Name_\(l), ''), l5.LV_Name_0) AS TMHM5,
            COALESCE(NULLIF(l6.LV_Name_\(l), ''), l6.LV_Name_0) AS TMHM6,
            COALESCE(NULLIF(l7.LV_Name_\(l), ''), l7.LV_Name_0) AS TMHM7
        FROM DB_MV_Basic AS m
        JOIN ID_MV_Name AS n ON m.MV_ID = n.MV_ID
        JOIN ID_ID_Type AS t ON m.Type_ID = t.ID_Type_ID
        JOIN ID_MV_Category AS c ON m.MV_Category_ID = c.MV_Category_ID
        JOIN ID_MV_Des AS d ON m.MV_ID = d.MV_ID
        JOIN ID_LV_Name AS l1 ON m.MV_Gen1LV_ID = l1.LV_ID
        JOIN ID_LV_Name AS l2 ON m.MV_Gen2LV_ID = l2.LV_ID
        JOIN ID_LV_Name AS l3 ON m.MV_Gen3LV_ID = l3.LV_ID
        JOIN ID_LV_Name AS l4 ON m.MV_Gen4LV_ID = l4.LV_ID
        JOIN ID_LV_Name AS l5 ON m.MV_Gen5LV_ID = l5.LV_ID
        JOIN ID_LV_Name AS l6 ON m.MV_Gen6LV_ID = l6.LV_ID
        JOIN ID_LV_Name AS l7 ON m.MV_Gen7LV_ID = l7.LV_ID
        ORDER BY m.MV_ID
        """

        let rows = try await database.rows(sql)
        var result: [Move] = []
        result.reserveCapacity(rows.count)
        for row in rows {
            guard let type = PokeType(rawValue: try row.int("Type_ID")),
                  let category = MoveCategory(rawValue: try row.int("MV_Category_ID")) else {
                continue
            }
            let levelIDs = [
                try row.int("MV_Gen1LV_ID"),
                try row.int("MV_Gen2LV_ID"),
                try row.int("MV_Gen3LV_ID"),
                try row.int("MV_Gen4LV_ID"),
                try row.int("MV_Gen5LV_ID"),
                try row.int("MV_Gen6LV_ID"),
                try row.int("MV_Gen7LV_ID"),
            ]
            let labels = [
                try row.string("TMHM1"),
                try row.string("TMHM2"),
                try row.string("TMHM3"),
                try row.string("TMHM4"),
                try row.string("TMHM5"),
                try row.string("TMHM6"),
                try row.string("TMHM7"),
            ].map { $0 == "---" ? "" : $0 }

            let rawDesc = try row.string("MV_Des").trimmingCharacters(in: .whitespacesAndNewlines)

            result.append(Move(
                id: try row.int("MV_ID"),
                name: try row.string("MV_Name"),
                generation: try row.int("Gen_ID"),
                type: type,
                typeName: try row.string("Type_Name"),
                category: category,
                categoryName: try row.string("Category_Name"),
                rangeID: try row.int("MV_Range_ID"),
                power: try row.int("MV_Power"),
                accuracy: try row.int("MV_Accuracy"),
                pp: try row.int("MV_PP"),
                priority: try row.int("MV_Priority"),
                tmhmLevelIDs: levelIDs,
                tmhmLabels: labels,
                description: rawDesc == "---" ? "" : rawDesc
            ))
        }
        return result
    }

    /// Loads one move by ID in `language`.
    static func load(id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Move? {
        let allMoves = try await all(in: database, language: language)
        return allMoves.first { $0.id == id }
    }
}

/// One Pokémon that can learn a specific move in a given `GameVersion` (`DB_PM_MV<version>`).
struct MoveLearner: Identifiable, Hashable, Sendable {
    let id: Int
    let pokemonID: Int
    let nationalDexNumber: Int
    let name: String
    let forme: String
    let type1: PokeType
    let type2: PokeType?
    let type1Name: String
    let type2Name: String?
    let levelID: Int
    let methodText: String

    var displayName: String {
        forme.isEmpty ? name : "\(name) (\(forme))"
    }

    var iconName: String {
        String(format: "PM_Small_%04d", pokemonID)
    }

    var methodCategory: LearnMethodCategory {
        LearnMethodCategory(levelID: levelID)
    }

    /// Loads all Pokémon that learn `moveID` in `version` and `language`.
    static func load(
        moveID: Int,
        version: GameVersion,
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [MoveLearner] {
        let l = language.rawValue
        let tableName = version.learnsetTableName
        let sql = """
        SELECT
            l.ID,
            l.PM_ID,
            l.LV_ID,
            b.PM_ID_Dex1,
            b.PM_Forme_ID,
            b.Type1_ID,
            b.Type2_ID,
            COALESCE(NULLIF(n.PM_Name_\(l), ''), n.PM_Name_0) AS PM_Name,
            COALESCE(NULLIF(f.PM_Forme_\(l), ''), f.PM_Forme_0) AS PM_Forme,
            COALESCE(NULLIF(t1.ID_Type_\(l), ''), t1.ID_Type_0) AS Type1_Name,
            COALESCE(NULLIF(t2.ID_Type_\(l), ''), t2.ID_Type_0) AS Type2_Name,
            COALESCE(NULLIF(lv.LV_Name_\(l), ''), lv.LV_Name_0, '') AS LV_Name
        FROM \(tableName) AS l
        JOIN DB_PM_Basic AS b ON l.PM_ID = b.PM_ID
        JOIN ID_PM_Name AS n ON b.PM_ID_Dex1 = n.PM_ID_Dex1
        JOIN ID_PM_Forme AS f ON b.PM_Forme_ID = f.PM_Forme_ID
        JOIN ID_ID_Type AS t1 ON b.Type1_ID = t1.ID_Type_ID
        JOIN ID_ID_Type AS t2 ON b.Type2_ID = t2.ID_Type_ID
        LEFT JOIN ID_LV_Name AS lv ON l.LV_ID = lv.LV_ID
        WHERE l.MV_ID = ?
        ORDER BY b.PM_ID_Dex1, l.PM_ID, l.LV_ID
        """

        let rows = try await database.rows(sql, [.integer(Int64(moveID))])
        var learners: [MoveLearner] = []
        learners.reserveCapacity(rows.count)
        for row in rows {
            guard let type1 = PokeType(rawValue: try row.int("Type1_ID")) else { continue }
            let type2ID = try row.int("Type2_ID")
            let type2 = type2ID > 0 ? PokeType(rawValue: type2ID) : nil
            let formeID = try row.int("PM_Forme_ID")
            let levelID = try row.int("LV_ID")
            let rawMethod = try row.string("LV_Name")

            learners.append(MoveLearner(
                id: try row.int("ID"),
                pokemonID: try row.int("PM_ID"),
                nationalDexNumber: try row.int("PM_ID_Dex1"),
                name: try row.string("PM_Name"),
                forme: formeID > 0 ? try row.string("PM_Forme") : "",
                type1: type1,
                type2: type2,
                type1Name: try row.string("Type1_Name"),
                type2Name: type2 != nil ? try row.string("Type2_Name") : nil,
                levelID: levelID,
                methodText: LearnMethodCategory.formatMethodText(rawMethod, levelID: levelID)
            ))
        }
        return learners
    }
}
