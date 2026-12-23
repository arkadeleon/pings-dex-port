//
//  VillagerRequest.swift
//  MH3G Dex
//
//  Created by Leon Li on 2026/12/23.
//

import DexAppKit
import Foundation

/// A Villager Request from `DB_VlgRqst`, joined with its localized name and reward description.
struct VillagerRequest: RowDecodable, Hashable, Sendable {
    let id: Int
    let name: String
    /// Required resource points.
    let resourcePoints: Int
    let reward: String

    init(row: Row) throws(DatabaseError) {
        id = try row.int("VlgRqst_ID")
        name = try row.string("VlgRqst_Name")
        resourcePoints = try row.int("Pt")
        reward = try row.string("VlgRqst_Reward")
    }

    func matches(_ search: (String) -> Bool) -> Bool {
        search(name) || search(reward)
    }
}

enum VillagerRequestQueries {
    static let sections: [DetailSectionSpec] = [
        DetailSectionSpec(
            id: "RequiredItems",
            title: String(localized: "RequiredItem", table: "Dex"),
            columns: [
                .name("Item", title: String(localized: "Item", table: "Dex"), width: 220),
                .number("Qty", title: String(localized: "Quantity", table: "Dex")),
            ],
            autosaveName: "VillagerRequestDetail.items"
        ),
    ]

    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [VillagerRequest] {
        try await database.fetch(VillagerRequest.self, select(language) + " ORDER BY A.VlgRqst_ID")
    }

    static func find(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> VillagerRequest? {
        try await database.fetchFirst(VillagerRequest.self, select(language) + " WHERE A.VlgRqst_ID = ?", [SQLValue(id)])
    }

    static func detail(_ id: Int, in database: Database, language: GameLanguage) async throws(DatabaseError) -> EntryDetail? {
        guard let request = try await find(id, in: database, language: language) else { return nil }
        var detail = EntryDetail(title: request.name)
        detail.stats = [
            (String(localized: "ResourcePoint", table: "Dex"), NumberText.dashForZero(request.resourcePoints)),
            (String(localized: "Reward", table: "Dex"), request.reward),
        ]
        detail.rows["RequiredItems"] = try await database.rows("""
            SELECT A.Itm_ID, B.\(language.column("Itm_Name_")) AS Itm_Name, A.Qty
            FROM DB_ItmtoVlgRqst AS A
            JOIN ID_Itm_Name AS B ON A.Itm_ID = B.Itm_ID
            WHERE A.VlgRqst_ID = ? ORDER BY A.ID
            """, [SQLValue(id)]).enumerated().map { index, row throws(DatabaseError) in
            let itemID = try row.int("Itm_ID")
            return DetailRow(
                index: index,
                values: [
                    .icon(String(format: "Itm_%04d", itemID), try row.string("Itm_Name")),
                    .number(try row.int("Qty")),
                ],
                links: [0 : Destination(module: .item, entryID: itemID)]
            )
        }
        return detail
    }

    private static func select(_ language: GameLanguage) -> String {
        """
        SELECT A.VlgRqst_ID, B.\(language.column("VlgRqst_Name_")) AS VlgRqst_Name,
               A.Pt, C.\(language.column("VlgRqst_Reward_")) AS VlgRqst_Reward
        FROM DB_VlgRqst AS A
        JOIN ID_VlgRqst_Name AS B ON A.VlgRqst_ID = B.VlgRqst_ID
        JOIN ID_VlgRqst_Reward AS C ON A.VlgRqst_ID = C.VlgRqst_ID
        """
    }
}
