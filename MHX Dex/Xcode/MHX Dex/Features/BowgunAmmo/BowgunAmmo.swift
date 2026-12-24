//
//  BowgunAmmo.swift
//  MHX Dex
//
//  Created by Leon Li on 2026/12/24.
//

import DexAppKit
import Foundation

/// One of the 41 ammo rows (`A01`…`A41` in `DB_BGAmmo`), with MHX item IDs (`98–129` and `1857–1897`).
struct Ammo: Hashable, Sendable {
    static let all: [Ammo] = [
        Ammo(code: "A01", key: "AmmoNormalS", itemIDs: [98, 99, 100], isShownByDefault: true),
        Ammo(code: "A02", key: "AmmoPierceS", itemIDs: [101, 102, 103], isShownByDefault: true),
        Ammo(code: "A03", key: "AmmoPelletS", itemIDs: [104, 105, 106]),
        Ammo(code: "A04", key: "AmmoCragS", itemIDs: [107, 108, 109]),
        Ammo(code: "A05", key: "AmmoClustS", itemIDs: [110, 111, 112]),
        Ammo(code: "A06", key: "AmmoFlamingS", itemIDs: [113, 1872]),
        Ammo(code: "A07", key: "AmmoWaterS", itemIDs: [114, 1873]),
        Ammo(code: "A08", key: "AmmoThunderS", itemIDs: [115, 1874]),
        Ammo(code: "A09", key: "AmmoFreezeS", itemIDs: [116, 1875]),
        Ammo(code: "A10", key: "AmmoDragonS", itemIDs: [117, 1876]),
        Ammo(code: "A11", key: "AmmoPoisonS", itemIDs: [118, 119], isShownByDefault: true),
        Ammo(code: "A12", key: "AmmoParaS", itemIDs: [120, 121], isShownByDefault: true),
        Ammo(code: "A13", key: "AmmoSleepS", itemIDs: [122, 123], isShownByDefault: true),
        Ammo(code: "A14", key: "AmmoExhaustS", itemIDs: [124, 125], isShownByDefault: true),
        Ammo(code: "A15", key: "AmmoRecoverS", itemIDs: [126, 127], isShownByDefault: true),
        Ammo(code: "A16", key: "AmmoPaintS", itemIDs: [128]),
        Ammo(code: "A17", key: "AmmoTranqS", itemIDs: [129]),
        Ammo(code: "A18", key: "AmmoGravelS", itemIDs: [1857]),
        Ammo(code: "A19", key: "AmmoWyvernFireS", itemIDs: [1858]),
        Ammo(code: "A20", key: "AmmoSlicingS", itemIDs: [1859, 1860]),
        Ammo(code: "A21", key: "AmmoBlastS", itemIDs: [1861, 1862]),
        Ammo(code: "A22", key: "AmmoDemonS", itemIDs: [1863, 1864]),
        Ammo(code: "A23", key: "AmmoArmorS", itemIDs: [1865, 1866]),
        Ammo(code: "A24", key: "AmmoDemonArmorS", itemIDs: [1897]),
        Ammo(code: "A25", key: "AmmoStrongS", itemIDs: [1867, 1868]),
        Ammo(code: "A26", key: "AmmoStrikeS", itemIDs: [1869, 1870]),
        Ammo(code: "A27", key: "AmmoStingS", itemIDs: [1871]),
        Ammo(code: "A28", key: "AmmoFlPierceS", itemIDs: [1877, 1878]),
        Ammo(code: "A29", key: "AmmoWaPierceS", itemIDs: [1879, 1880]),
        Ammo(code: "A30", key: "AmmoThPierceS", itemIDs: [1881, 1882]),
        Ammo(code: "A31", key: "AmmoFrPierceS", itemIDs: [1883, 1884]),
        Ammo(code: "A32", key: "AmmoLargeShellS", itemIDs: [1885, 1886]),
        Ammo(code: "A33", key: "AmmoDistanceS", itemIDs: [1887, 1888]),
        Ammo(code: "A34", key: "AmmoExplosiveGrenade", itemIDs: [1889]),
        Ammo(code: "A35", key: "AmmoShrapnel", itemIDs: [1890]),
        Ammo(code: "A36", key: "AmmoStrongLightS", itemIDs: [1891]),
        Ammo(code: "A37", key: "AmmoToxicS", itemIDs: [1892]),
        Ammo(code: "A38", key: "AmmoFlashS", itemIDs: [1893]),
        Ammo(code: "A39", key: "AmmoDungS", itemIDs: [1894]),
        Ammo(code: "A40", key: "AmmoHealS", itemIDs: [1895]),
        Ammo(code: "A41", key: "AmmoWideRangeS", itemIDs: [1896]),
    ]

    let code: String
    let key: String
    let itemIDs: [Int]
    var isShownByDefault = false

    var name: String {
        String(localized: String.LocalizationValue(key), table: "Dex")
    }

    var levels: ClosedRange<Int> {
        1...itemIDs.count
    }

    func columnID(level: Int) -> String {
        "\(code)_\(level)"
    }

    func title(level: Int) -> String {
        itemIDs.count == 1 ? name : "\(name) Lv\(level)"
    }
}

/// A light or heavy bowgun's ammo from `DB_BGAmmo`.
struct BowgunAmmo: RowDecodable, Hashable, Sendable {
    struct Load: Hashable, Sendable {
        let quantity: Int
        let specialQuantity: Int
        let isDefault: Bool?
    }

    let id: Int
    let name: String
    let type: Int
    let rarity: Int
    let loads: [String : Load]

    var iconName: String {
        String(format: "Wpn_%02d%02d", type, rarity)
    }

    init(row: Row) throws(DatabaseError) {
        id = try row.int("Wpn_ID")
        name = try row.string("Wpn_Name")
        type = try row.int("Wpn_Type_ID")
        rarity = try row.int("Rare")
        var loads: [String : Load] = [:]
        for ammo in Ammo.all {
            for level in ammo.levels {
                let column = ammo.columnID(level: level)
                let isDefault = row["\(column)_Default"] == nil ? nil : try row.optionalInt("\(column)_Default")
                loads[column] = Load(
                    quantity: try row.int("\(column)_Qty"),
                    specialQuantity: try row.int("\(column)_SpQty"),
                    isDefault: isDefault.map { $0 != 0 }
                )
            }
        }
        self.loads = loads
    }

    func capabilities(of ammo: Ammo) -> Set<Int> {
        var values: Set<Int> = []
        for level in ammo.levels {
            guard let load = loads[ammo.columnID(level: level)] else { continue }
            if load.quantity > 0 { values.insert(level) }
            if load.specialQuantity > 0 { values.insert(level + 3) }
        }
        return values
    }
}

enum BowgunAmmoQueries {
    static func all(in database: Database, language: GameLanguage) async throws(DatabaseError) -> [BowgunAmmo] {
        try await database.fetch(BowgunAmmo.self, """
            SELECT A.*, B.\(language.column("Wpn_Name_")) AS Wpn_Name, C.Wpn_Type_ID, C.Rare
            FROM DB_BGAmmo AS A
            JOIN ID_Wpn_Name AS B ON A.Wpn_ID = B.Wpn_ID
            JOIN DB_Wpn AS C ON A.Wpn_ID = C.Wpn_ID
            WHERE A.Wpn_ID > 0 ORDER BY A.Wpn_ID
            """)
    }
}
