//
//  Item.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import DexAppKit
import Foundation

/// Active Bag pockets in `DB_IT_Basic.IT_Bag_ID` (`IT_IsValid = 1`).
/// Pocket 4 (TMs/HMs) has no valid rows in `DB_IT_Basic` and is handled in the Moves module.
enum ItemBagPocket: Int, CaseIterable, Hashable, Codable, Sendable {
    case items = 1
    case medicine = 2
    case pokeBalls = 3
    case berries = 5
    case mail = 6
    case battleItems = 7
    case keyItems = 8

    var iconName: String {
        "IT_Bag_\(rawValue)"
    }

    var title: String {
        switch self {
        case .items: String(localized: "Items")
        case .medicine: String(localized: "Medicine")
        case .pokeBalls: String(localized: "Poké Balls")
        case .berries: String(localized: "Berries")
        case .mail: String(localized: "Mail")
        case .battleItems: String(localized: "Battle Items")
        case .keyItems: String(localized: "Key Items")
        }
    }
}

/// One valid item row (`IT_IsValid = 1`) from `DB_IT_Basic` joined with localized name and description.
struct Item: Identifiable, Hashable, Sendable {
    let id: Int
    let name: String
    let price: Int
    let bagPocket: ItemBagPocket
    /// Generations `1...7` in which this item appears.
    let generations: Set<Int>
    let isInBattle: Bool
    let isOutBattle: Bool
    let isOneTime: Bool
    let isHeldEffect: Bool
    let isEvolveRelated: Bool
    let description: String

    var smallIconName: String {
        String(format: "IT_Small_%03d", id)
    }

    var artworkName: String {
        String(format: "IT_Big_%03d", id)
    }

    var sellPrice: Int {
        price > 0 ? price / 2 : 0
    }

    var formattedPrice: String {
        price > 0 ? "₽\(price.formatted())" : "–"
    }

    var formattedSellPrice: String {
        sellPrice > 0 ? "₽\(sellPrice.formatted())" : "–"
    }

    /// Compact summary of generations (e.g. `"1–7"` or `"3, 5–7"`).
    var generationsSummary: String {
        let sorted = generations.sorted()
        guard !sorted.isEmpty else { return "–" }
        var ranges: [String] = []
        var start = sorted[0]
        var end = sorted[0]
        for gen in sorted.dropFirst() {
            if gen == end + 1 {
                end = gen
            } else {
                ranges.append(start == end ? "\(start)" : "\(start)–\(end)")
                start = gen
                end = gen
            }
        }
        ranges.append(start == end ? "\(start)" : "\(start)–\(end)")
        return ranges.joined(separator: ", ")
    }

    private static func selectSQL(language: GameLanguage, whereClause: String) -> String {
        let l = language.rawValue
        return """
        SELECT
            i.IT_ID,
            i.Price,
            i.IT_Bag_ID,
            i.IT_IsInGen1, i.IT_IsInGen2, i.IT_IsInGen3, i.IT_IsInGen4,
            i.IT_IsInGen5, i.IT_IsInGen6, i.IT_IsInGen7,
            i.IT_IsInBattle,
            i.IT_IsOutBattle,
            i.IT_IsOneTime,
            i.IT_IsHeldEffect,
            i.IT_IsEvolveRelated,
            COALESCE(NULLIF(n.IT_Name_\(l), ''), n.IT_Name_0) AS IT_Name,
            COALESCE(NULLIF(NULLIF(d.IT_Des_\(l), ''), '---'), d.IT_Des_0) AS IT_Des
        FROM DB_IT_Basic AS i
        JOIN ID_IT_Name AS n ON i.IT_ID = n.IT_ID
        JOIN ID_IT_Des AS d ON i.IT_ID = d.IT_ID
        WHERE \(whereClause)
        ORDER BY i.IT_ID
        """
    }

    private static func decode(_ row: Row) throws(DatabaseError) -> Item? {
        guard let pocket = ItemBagPocket(rawValue: try row.int("IT_Bag_ID")) else { return nil }
        var gens: Set<Int> = []
        for g in 1...7 where try row.int("IT_IsInGen\(g)") == 1 {
            gens.insert(g)
        }
        let rawDesc = try row.string("IT_Des").trimmingCharacters(in: .whitespacesAndNewlines)
        return Item(
            id: try row.int("IT_ID"),
            name: try row.string("IT_Name"),
            price: try row.int("Price"),
            bagPocket: pocket,
            generations: gens,
            isInBattle: try row.int("IT_IsInBattle") == 1,
            isOutBattle: try row.int("IT_IsOutBattle") == 1,
            isOneTime: try row.int("IT_IsOneTime") == 1,
            isHeldEffect: try row.int("IT_IsHeldEffect") == 1,
            isEvolveRelated: try row.int("IT_IsEvolveRelated") == 1,
            description: rawDesc == "---" ? "" : rawDesc
        )
    }

    /// Loads all 728 valid items (`IT_IsValid = 1`) in `language`.
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [Item] {
        let rows = try await database.rows(selectSQL(language: language, whereClause: "i.IT_IsValid = 1"))
        var result: [Item] = []
        result.reserveCapacity(rows.count)
        for row in rows {
            if let item = try decode(row) {
                result.append(item)
            }
        }
        return result
    }

    /// Loads a single item by `id` in `language`.
    static func load(id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> Item? {
        guard id > 0 else { return nil }
        let rows = try await database.rows(
            selectSQL(language: language, whereClause: "i.IT_IsValid = 1 AND i.IT_ID = ?"),
            [.integer(Int64(id))]
        )
        guard let row = rows.first else { return nil }
        return try decode(row)
    }
}

/// One Pokémon evolution edge in `DB_PM_Evo` that requires a specific item (`PM_EvoSubType_ID = IT_ID`).
struct ItemEvolution: Identifiable, Hashable, Sendable {
    /// `ID_PM_EvoType.PM_EvoType_ID` values whose `PM_EvoSubType_ID` references `DB_IT_Basic.IT_ID`.
    static let evolutionTypeIDs: [Int] = [3, 7, 18, 19, 20, 21, 28]

    let id: Int
    let fromID: Int
    let fromDisplayName: String
    let toID: Int
    let toDisplayName: String
    let method: String

    var fromIconName: String {
        String(format: "PM_Small_%04d", fromID)
    }

    var toIconName: String {
        String(format: "PM_Small_%04d", toID)
    }

    /// Loads all Pokémon evolutions that use `itemID` in `language`.
    static func load(
        itemID: Int,
        in database: Database,
        language: GameLanguage
    ) async throws(DatabaseError) -> [ItemEvolution] {
        guard itemID > 0 else { return [] }
        let l = language.rawValue
        let typeList = evolutionTypeIDs.map(String.init).joined(separator: ", ")
        let sql = """
        SELECT
            e.PM_ID_Pre,
            e.PM_ID,
            COALESCE(NULLIF(et.PM_EvoType_\(l), ''), et.PM_EvoType_0) AS Method,
            pf.PM_Forme_ID AS PreFormeID,
            COALESCE(NULLIF(pn.PM_Name_\(l), ''), pn.PM_Name_0) AS PreName,
            COALESCE(NULLIF(pfo.PM_Forme_\(l), ''), pfo.PM_Forme_0) AS PreForme,
            tf.PM_Forme_ID AS PostFormeID,
            COALESCE(NULLIF(tn.PM_Name_\(l), ''), tn.PM_Name_0) AS PostName,
            COALESCE(NULLIF(tfo.PM_Forme_\(l), ''), tfo.PM_Forme_0) AS PostForme
        FROM DB_PM_Evo AS e
        JOIN ID_PM_EvoType AS et ON e.PM_EvoType_ID = et.PM_EvoType_ID
        JOIN DB_PM_Basic AS pf ON e.PM_ID_Pre = pf.PM_ID
        JOIN ID_PM_Name AS pn ON pf.PM_ID_Dex1 = pn.PM_ID_Dex1
        JOIN ID_PM_Forme AS pfo ON pf.PM_Forme_ID = pfo.PM_Forme_ID
        JOIN DB_PM_Basic AS tf ON e.PM_ID = tf.PM_ID
        JOIN ID_PM_Name AS tn ON tf.PM_ID_Dex1 = tn.PM_ID_Dex1
        JOIN ID_PM_Forme AS tfo ON tf.PM_Forme_ID = tfo.PM_Forme_ID
        WHERE e.PM_ID_Pre > 0
          AND e.PM_EvoType_ID IN (\(typeList))
          AND e.PM_EvoSubType_ID = ?
        ORDER BY pf.PM_ID_Dex1, e.PM_ID_Pre, e.PM_ID
        """

        let rows = try await database.rows(sql, [.integer(Int64(itemID))])
        return try rows.enumerated().map { index, row throws(DatabaseError) in
            let preName = try row.string("PreName")
            let preForme = (try row.int("PreFormeID")) > 0 ? try row.string("PreForme") : ""
            let postName = try row.string("PostName")
            let postForme = (try row.int("PostFormeID")) > 0 ? try row.string("PostForme") : ""

            return ItemEvolution(
                id: index,
                fromID: try row.int("PM_ID_Pre"),
                fromDisplayName: preForme.isEmpty ? preName : "\(preName) (\(preForme))",
                toID: try row.int("PM_ID"),
                toDisplayName: postForme.isEmpty ? postName : "\(postName) (\(postForme))",
                method: try row.string("Method")
            )
        }
    }
}
