//
//  WyporiumTrade.swift
//  MH4G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation

/// A Wyporium material trade from `DB_ItmtoWwt`, in `Wwt_ID` order.
struct WyporiumTrade: RowDecodable, Hashable, Sendable {
    let id: Int
    /// The monster material received from the Wyporium.
    let itemInID: Int
    let itemIn: String
    /// Primary material traded in.
    let itemOut1ID: Int
    let itemOut1: String
    /// Optional second material traded in (`-1` when none).
    let itemOut2ID: Int
    let itemOut2: String
    /// Quest required to unlock this trade.
    let questID: Int
    let questName: String

    var itemInIconName: String {
        String(format: "Itm_%04d", itemInID)
    }

    var itemOut1IconName: String {
        String(format: "Itm_%04d", itemOut1ID)
    }

    var itemOut2IconName: String? {
        itemOut2ID > 0 ? String(format: "Itm_%04d", itemOut2ID) : nil
    }

    var itemOut2Text: String {
        itemOut2ID > 0 ? itemOut2 : "–"
    }

    var questText: String {
        questID > 0 && questName != "---" ? questName : "–"
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Wwt_ID")
        itemInID = try row.int("ItmIn_ID")
        itemIn = try row.string("ItmIn_Name")
        itemOut1ID = try row.int("ItmOut1_ID")
        itemOut1 = try row.string("ItmOut1_Name")
        itemOut2ID = try row.int("ItmOut2_ID")
        itemOut2 = try row.string("ItmOut2_Name")
        questID = try row.int("Qst_ID")
        questName = try row.string("Qst_Name")
    }

    func matches(_ search: (String) -> Bool) -> Bool {
        search(itemIn) || search(itemOut1) || (itemOut2ID > 0 && search(itemOut2)) || search(questName)
    }
}

enum WyporiumTradeQueries {
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [WyporiumTrade] {
        let itemName = language.column("Itm_Name_")
        return try await database.fetch(WyporiumTrade.self, """
            SELECT A.Wwt_ID, A.ItmIn_ID, B.\(itemName) AS ItmIn_Name,
                   A.ItmOut1_ID, C.\(itemName) AS ItmOut1_Name,
                   A.ItmOut2_ID, D.\(itemName) AS ItmOut2_Name,
                   A.Qst_ID, E.\(language.column("Qst_Name_")) AS Qst_Name
            FROM DB_ItmtoWwt AS A
            JOIN ID_Itm_Name AS B ON A.ItmIn_ID = B.Itm_ID
            JOIN ID_Itm_Name AS C ON A.ItmOut1_ID = C.Itm_ID
            JOIN ID_Itm_Name AS D ON A.ItmOut2_ID = D.Itm_ID
            JOIN ID_Qst_Name AS E ON A.Qst_ID = E.Qst_ID
            WHERE A.Wwt_ID > 0
            ORDER BY A.Wwt_ID
            """)
    }
}
