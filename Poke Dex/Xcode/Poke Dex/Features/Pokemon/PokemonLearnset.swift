//
//  PokemonLearnset.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import DexAppKit
import Foundation

/// High-level learnset acquisition bucket derived from `ID_LV_Name.LV_ID`.
enum LearnMethodCategory: Int, CaseIterable, Hashable, Sendable {
    case all = 0
    case levelUp
    case tmhm
    case egg
    case tutor
    case other

    init(levelID: Int) {
        switch levelID {
        case 0...100: self = .levelUp
        case 101...299: self = .tmhm
        case 301: self = .egg
        case 302: self = .tutor
        default: self = .other
        }
    }

    var title: String {
        switch self {
        case .all: String(localized: "All")
        case .levelUp: String(localized: "Level", table: "Dex")
        case .tmhm: String(localized: "TMHM", table: "Dex")
        case .egg: String(localized: "Egg")
        case .tutor: String(localized: "Tutor")
        case .other: String(localized: "Other", table: "Dex")
        }
    }

    /// Formats a learn-method label from `ID_LV_Name`, falling back to `"Evolution"` for Gen 7's `LV_ID = 0`.
    static func formatMethodText(_ raw: String, levelID: Int) -> String {
        if !raw.isEmpty {
            return raw
        }
        return levelID == 0 ? String(localized: "Evolution", table: "Dex") : "–"
    }
}

/// One row in a Pokémon's version-specific learnset (`DB_PM_MV<version>`).
struct PokemonLearnsetEntry: Identifiable, Hashable, Sendable {
    let id: Int
    let moveID: Int
    let levelID: Int
    let methodText: String
    let moveName: String
    let type: PokeType
    let typeName: String
    let categoryID: Int
    let categoryName: String
    let power: Int
    let accuracy: Int
    let pp: Int
    let priority: Int

    var methodCategory: LearnMethodCategory {
        LearnMethodCategory(levelID: levelID)
    }

    var categoryIconName: String? {
        categoryID > 0 ? "MV_Category_\(categoryID)" : nil
    }

    /// Loads the learnset for `pokemonID` in `version` and `language`, preserving database learnset order.
    static func load(
        pokemonID: Int,
        version: GameVersion,
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [PokemonLearnsetEntry] {
        let l = language.rawValue
        let tableName = version.learnsetTableName
        let sql = """
        SELECT
            l.ID,
            l.LV_ID,
            l.MV_ID,
            COALESCE(NULLIF(lv.LV_Name_\(l), ''), lv.LV_Name_0, '') AS LV_Name,
            COALESCE(NULLIF(mn.MV_Name_\(l), ''), mn.MV_Name_0) AS MV_Name,
            m.Type_ID,
            COALESCE(NULLIF(t.ID_Type_\(l), ''), t.ID_Type_0) AS Type_Name,
            m.MV_Category_ID,
            COALESCE(NULLIF(cat.MV_Category_\(l), ''), cat.MV_Category_0) AS Category_Name,
            m.MV_Power,
            m.MV_Accuracy,
            m.MV_PP,
            m.MV_Priority
        FROM \(tableName) AS l
        LEFT JOIN ID_LV_Name AS lv ON l.LV_ID = lv.LV_ID
        JOIN DB_MV_Basic AS m ON l.MV_ID = m.MV_ID
        JOIN ID_MV_Name AS mn ON m.MV_ID = mn.MV_ID
        JOIN ID_ID_Type AS t ON m.Type_ID = t.ID_Type_ID
        JOIN ID_MV_Category AS cat ON m.MV_Category_ID = cat.MV_Category_ID
        WHERE l.PM_ID = ?
        ORDER BY l.ID
        """

        let rows = try await database.rows(sql, [.integer(Int64(pokemonID))])
        var entries: [PokemonLearnsetEntry] = []
        entries.reserveCapacity(rows.count)
        for row in rows {
            let typeID = try row.int("Type_ID")
            guard let type = PokeType(rawValue: typeID) else { continue }
            let levelID = try row.int("LV_ID")
            let rawMethod = try row.string("LV_Name")
            entries.append(PokemonLearnsetEntry(
                id: try row.int("ID"),
                moveID: try row.int("MV_ID"),
                levelID: levelID,
                methodText: LearnMethodCategory.formatMethodText(rawMethod, levelID: levelID),
                moveName: try row.string("MV_Name"),
                type: type,
                typeName: try row.string("Type_Name"),
                categoryID: try row.int("MV_Category_ID"),
                categoryName: try row.string("Category_Name"),
                power: try row.int("MV_Power"),
                accuracy: try row.int("MV_Accuracy"),
                pp: try row.int("MV_PP"),
                priority: try row.int("MV_Priority")
            ))
        }
        return entries
    }
}
