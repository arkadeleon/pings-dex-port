//
//  VeggieElderTrade.swift
//  MH4G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation

/// A Veggie Elder trade from `DB_ItmtoVet` with its items' and location's names, in `Vet_ID` order.
struct VeggieElderTrade: RowDecodable, Hashable, Sendable {
    let id: Int
    /// The item the elder gives.
    let itemOutID: Int
    let itemOut: String
    /// The item he takes for it, or −1 ("---") when he gives it for nothing.
    let itemInID: Int
    let itemIn: String
    let quantity: Int
    /// 0–1.
    let chance: Double
    /// −1 ("---") for trades at any location.
    let locationID: Int
    let location: String

    var itemOutIconName: String {
        String(format: "Itm_%04d", itemOutID)
    }

    var itemInIconName: String? {
        itemInID > 0 ? String(format: "Itm_%04d", itemInID) : nil
    }

    var itemInText: String {
        itemInID < 1 ? "–" : itemIn
    }

    var locationText: String {
        locationID < 1 ? "–" : location
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Vet_ID")
        itemOutID = try row.int("ItmOut_ID")
        itemOut = try row.string("ItmOut_Name")
        itemInID = try row.int("ItmIn_ID")
        itemIn = try row.string("ItmIn_Name")
        quantity = try row.int("Qty")
        chance = try row.double("Pct")
        locationID = try row.int("Loc_ID")
        location = try row.string("Loc_Name")
    }

    func matches(_ search: (String) -> Bool) -> Bool {
        search(itemOut) || search(itemIn) || (locationID > 0 && search(location))
    }
}

enum VeggieElderQueries {
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [VeggieElderTrade] {
        let name = language.column("Itm_Name_")
        return try await database.fetch(VeggieElderTrade.self, """
            SELECT A.Vet_ID, A.ItmOut_ID, B.\(name) AS ItmOut_Name, A.ItmIn_ID, C.\(name) AS ItmIn_Name,
                   Qty, Pct, A.Loc_ID, D.\(language.column("Loc_Name_")) AS Loc_Name
            FROM DB_ItmtoVet AS A
            JOIN ID_Itm_Name AS B ON A.ItmOut_ID = B.Itm_ID
            JOIN ID_Itm_Name AS C ON A.ItmIn_ID = C.Itm_ID
            JOIN ID_Loc_Name AS D ON A.Loc_ID = D.Loc_ID
            ORDER BY A.Vet_ID
            """)
    }

    static func locationOptions(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [FilterGroup.Option] {
        try await database.rows("""
            SELECT DISTINCT A.Loc_ID AS ID, B.\(language.column("Loc_Name_")) AS Name
            FROM DB_ItmtoVet AS A
            JOIN ID_Loc_Name AS B ON A.Loc_ID = B.Loc_ID
            WHERE A.Loc_ID > 0
            ORDER BY A.Loc_ID
            """).map { row throws(DatabaseError) in
            FilterGroup.Option(value: try row.int("ID"), title: try row.string("Name"))
        }
    }
}
